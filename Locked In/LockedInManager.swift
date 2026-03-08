import Foundation
import UIKit
import CoreMotion
import ActivityKit
import SwiftUI
import Combine

@MainActor
class LockedInManager: ObservableObject {
    @Published var currentSession: FlowSession?
    @Published var isInFlow = false
    @Published var flowDuration: TimeInterval = 0
    @Published var distractionDuration: TimeInterval = 0
    @Published var events: [LockedInEvent] = []
    @Published var isDeviceLocked = false
    
    private var flowTimer: Timer?
    private var distractionTimer: Timer?
    
    // Track which timer is active
    @Published private(set) var timerState: TimerState = .none

    
    // Update enum to be public
    enum TimerState: String {
        case none
        case flow
        case distraction
    }
    
    // Misc properties
    private var sessionStartTime: Date?
    private var backgroundTask: UIBackgroundTaskIdentifier = .invalid
    private var backgroundTaskTimer: Timer?
    private var lastUpdateTime: Date = Date()
    
    private var userInteractedWithLockScreen: Bool = false
    private let deviceFlatThreshold: Double = 0.9
    
    private var originalAppearance: UIUserInterfaceStyle?
    
    private var screenObserver: NSObjectProtocol?
    
    private var currentScreenState: ScreenState = .locked
    
    private let screenOnThreshold: TimeInterval = 10.0  // New: threshold for considering screen interaction
    private var screenOnTime: Date?  // New: track when screen became active
    
    private let backgroundTaskTimeout: TimeInterval = 25.0  // Reduced from 30s
    private var isBackgroundTaskActive = false
    private var backgroundTaskRenewalTimer: Timer?
    
    private var lastTimerUpdate = Date()
    
    private var activeTimer: Timer?
    private var lastTimerTick = Date()
    
    // Add new property
    @Published private(set) var isPaused = false
    
    @Published var savedSessions: [SavedSession] = []
    
    private var liveActivity: Activity<TimerAttributes>?
    
    private var lastLiveActivityUpdate = Date()
    
    // Add these missing timer properties:
    private var timerCancellable: AnyCancellable?
    private let timer = Timer.publish(every: 3, on: .main, in: .common).autoconnect()
    
    // Add error handling
    @Published private(set) var error: Error?
    
    // Date-based timing properties
    private var flowStartTime: Date?
    private var distractionStartTime: Date?
    private var pauseStartTime: Date?
    private var accumulatedFlowTime: TimeInterval = 0
    private var accumulatedDistractionTime: TimeInterval = 0
    private var lastStateChangeTime: Date?
    
    // Background timing support
    private var backgroundEnterTime: Date?
    private var foregroundEnterTime: Date?
    
    // Add these properties around line 20, with other published properties:
    @Published var lastSessionFlowDuration: TimeInterval = 0
    @Published var lastSessionDistractionDuration: TimeInterval = 0
    @Published var lastSessionEvents: [LockedInEvent] = []
    
    private let debugMode = false // Set to false for production
    
    private var lastLiveActivityUpdateTime = Date()
    private var lastLiveActivityIsFlow: Bool?
    private var lastLiveActivityIsPaused: Bool?
    
    private var motionManager: CMMotionManager?
    
    private func debugPrint(_ message: String) {
        #if DEBUG
        if debugMode {
            print(message)
        }
        #endif
    }
    
    struct FlowSession {
        var startTime: Date
        var endTime: Date
    }
    
    // MARK: - Initialization
    
    init() {
        loadSessions()
        restoreTimerState() // Restore saved state first
        setupNotificationObservers()
        setupMotionDetection()
        setupTimer()
        
        // Update durations immediately if restoring a session
        if isInFlow {
            updateCalculatedDurations()
            updateLiveActivity()
        }
    }
    
    private func setupTimer() {
        timerCancellable = timer.sink { [weak self] _ in
            guard let self = self,
                  self.isInFlow,
                  !self.isPaused else { return }
            
            DispatchQueue.main.async {
                // Just update calculations - UI updates happen immediately on state changes
                self.updateCalculatedDurations()
                
                // Only update live activity periodically for time-based updates (not state changes)
                // State changes trigger immediate updates via setTimerState()
            }
        }
    }
    
    func updateCalculatedDurations() {
        let now = Date()
        
        // Calculate flow duration
        if let flowStart = flowStartTime {
            let flowElapsed = now.timeIntervalSince(flowStart)
            flowDuration = accumulatedFlowTime + flowElapsed
            debugPrint("Flow: accumulated=\(accumulatedFlowTime)s + current=\(flowElapsed)s = total=\(flowDuration)s")
        } else {
            flowDuration = accumulatedFlowTime
            debugPrint("Flow: total=\(flowDuration)s (no active timer)")
        }
        
        // Calculate distraction duration  
        if let distractionStart = distractionStartTime {
            let distractionElapsed = now.timeIntervalSince(distractionStart)
            distractionDuration = accumulatedDistractionTime + distractionElapsed
            debugPrint("Distraction: accumulated=\(accumulatedDistractionTime)s + current=\(distractionElapsed)s = total=\(distractionDuration)s")
        } else {
            distractionDuration = accumulatedDistractionTime
            debugPrint("Distraction: total=\(distractionDuration)s (no active timer)")
        }
    }
    
    deinit {
        timerCancellable?.cancel()
        motionManager?.stopDeviceMotionUpdates()
        if let observer = screenObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        
        // Fix the main actor isolation issues
        Task { @MainActor in
            endBackgroundTask()
            endLiveActivity()
        }
    }
    
    // MARK: - Public Methods
    
    func startSession() async {
        do {
            guard sessionStartTime == nil else {
                throw LockedInError.sessionAlreadyRunning
            }
            
            debugPrint("Starting new session...")
            
            sessionStartTime = Date()
            isInFlow = true
            isPaused = false
            flowDuration = 0
            distractionDuration = 0
            events.removeAll()
            
            // Restart motion detection and timer
            restartObserversAndMonitoring()
            
            logEvent(type: .sessionStart)
            setTimerState(.flow)
            registerBackgroundTask()
            startLiveActivity()
            
            debugPrint("Session started successfully")
            
        } catch {
            handleError(error)
            await endSession()
        }
    }
    
    func togglePause() {
        guard isInFlow else { return }
        
        DispatchQueue.main.async {
            self.isPaused.toggle()
            if self.isPaused {
                self.endBackgroundTask()
                self.logEvent(type: .flowPaused)
            } else {
                self.registerBackgroundTask()
                self.determineTimerState()
                self.logEvent(type: .flowResumed)
            }
            
            self.updateLiveActivity()
        }
    }
    
    func endSession() async {
        await MainActor.run {
            debugPrint("🛑 Ending session - starting cleanup...")
            
            // Calculate final durations first
            updateCalculatedDurations() // This stays private
            
            // Store final session data for summary view
            lastSessionFlowDuration = flowDuration
            lastSessionDistractionDuration = distractionDuration
            lastSessionEvents = events
            
            // Log session end event
            logEvent(type: .sessionEnd)
            
            // Save current session if one exists
            if let startTime = sessionStartTime {
                let session = createSavedSession(
                    flowDuration: flowDuration,
                    distractionDuration: distractionDuration
                )
                savedSessions.insert(session, at: 0)
                saveSessions()
                debugPrint("✅ Session saved with flow: \(flowDuration)s, distraction: \(distractionDuration)s")
            }
            
            // NOW reset session flags to stop all monitoring
            isInFlow = false
            isPaused = false
            sessionStartTime = nil
            timerState = .none
            
            // Clear UserDefaults IMMEDIATELY to prevent restoration
            UserDefaults.standard.removeObject(forKey: "LockedInTimerState")
            
            // Reset timing variables (but keep lastSession* variables intact)
            flowDuration = 0
            distractionDuration = 0
            accumulatedFlowTime = 0
            accumulatedDistractionTime = 0
            flowStartTime = nil
            distractionStartTime = nil
            pauseStartTime = nil
            lastStateChangeTime = nil
            
            // Reset device state
            isDeviceLocked = false
            currentScreenState = .locked
            
            // Clear events (but keep lastSessionEvents intact)
            events.removeAll()
            
            // Stop motion detection safely
            motionManager?.stopDeviceMotionUpdates()
            motionManager = nil  // Clear reference
            
            // End background tasks
            endBackgroundTask()
            
            // End live activity
            endLiveActivity()
            
            debugPrint("🛑 Session cleanup complete")
            debugPrint("Final durations captured: flow=\(lastSessionFlowDuration)s, distraction=\(lastSessionDistractionDuration)s")
        }
    }
    
    // MARK: - Timer Handling
    
    private func setTimerState(_ newState: TimerState) {
        guard isInFlow else {
            debugPrint("Ignoring timer state change - not in active session")
            return
        }
        
        guard !isPaused else { return }
        
        let now = Date()
        let maxReasonableInterval: TimeInterval = 3600
        
        // Accumulate time from previous state with safety checks
        switch timerState {
        case .flow:
            if let flowStart = flowStartTime {
                let interval = now.timeIntervalSince(flowStart)
                if interval > 0 && interval < maxReasonableInterval {
                    accumulatedFlowTime += interval
                    debugPrint("Adding \(interval)s to flow time")
                } else {
                    debugPrint("⚠️ Suspicious flow interval: \(interval)s - not adding to total")
                }
            }
            flowStartTime = nil
        case .distraction:
            if let distractionStart = distractionStartTime {
                let interval = now.timeIntervalSince(distractionStart)
                if interval > 0 && interval < maxReasonableInterval {
                    accumulatedDistractionTime += interval
                    debugPrint("Adding \(interval)s to distraction time")
                } else {
                    debugPrint("⚠️ Suspicious distraction interval: \(interval)s - not adding to total")
                }
            }
            distractionStartTime = nil
        case .none:
            break
        }
        
        // Set new state
        let oldState = timerState
        timerState = newState
        lastStateChangeTime = now
        
        switch newState {
        case .flow:
            flowStartTime = now
            debugPrint("🟢 Started flow timer")
        case .distraction:
            distractionStartTime = now
            debugPrint("🟡 Started distraction timer")
        case .none:
            flowStartTime = nil
            distractionStartTime = nil
            debugPrint("⚪ Stopped all timers")
        }
        
        // 🔥 IMMEDIATE live activity update on state change
        if oldState != newState {
            updateLiveActivity()
        }
        
        if isInFlow {
            saveTimerState()
        }
    }
    
    // MARK: - Screen State Changes
    
    private func setScreenState(_ newState: ScreenState) {
        guard currentScreenState != newState else { return }
        
        DispatchQueue.main.async {
            self.currentScreenState = newState
            self.determineTimerState() // Recalculate timer state whenever screen state changes
        }
    }
    
    // MARK: - Notification Observers
    
    private func setupNotificationObservers() {
        // Lock/unlock notifications
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleDeviceLock),
            name: UIApplication.protectedDataWillBecomeUnavailableNotification,
            object: nil
        )
        
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleDeviceUnlock),
            name: UIApplication.protectedDataDidBecomeAvailableNotification,
            object: nil
        )
        
        // App state transitions
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppStateChange),
            name: UIApplication.didEnterBackgroundNotification,
            object: nil
        )
        
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppStateChange),
            name: UIApplication.willEnterForegroundNotification,
            object: nil
        )
        
        // Add observer for when app becomes active (including Live Activity taps)
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppBecameActive),
            name: UIApplication.didBecomeActiveNotification,
            object: nil
        )
    }
    
    // MARK: - Motion Detection
    
    private func setupMotionDetection() {
        // Ensure we're on the main actor
        motionManager = CMMotionManager()
        guard let motionManager = motionManager else { return }
        
        // Reduced frequency for better battery life
        motionManager.deviceMotionUpdateInterval = 2.0
        
        // Use main queue but with reduced frequency
        motionManager.startDeviceMotionUpdates(to: OperationQueue.main) { [weak self] motion, error in
            guard let self = self,
                  let motion = motion,
                  self.isInFlow else { return }
            
            let isFlat = abs(motion.gravity.z) > self.deviceFlatThreshold
            
            if isFlat && self.currentScreenState != .locked {
                if self.isDeviceLocked ||
                   UIApplication.shared.applicationState == .active {
                    self.logEvent(type: .phonePutDown)
                    self.setScreenState(.locked)
                    self.setTimerState(.flow)
                }
            } else if !isFlat && self.currentScreenState == .locked && self.isDeviceLocked {
                self.logEvent(type: .phonePickedUp)
                self.setScreenState(.brightWithInteraction)
                self.setTimerState(.distraction)
            }
        }
    }

    // MARK: - Helpers
    
    private func formatTimers() -> String {
        return String(format: "[Flow: %02d:%02d:%02d, Distraction: %02d:%02d:%02d]",
                      Int(flowDuration) / 3600, Int(flowDuration) / 60 % 60, Int(flowDuration) % 60,
                      Int(distractionDuration) / 3600, Int(distractionDuration) / 60 % 60, Int(distractionDuration) % 60)
    }
    
    private func logEvent(type: LockedInEventType, brightness: Float? = nil) {
        let event = LockedInEvent(
            id: UUID(),
            type: type,
            timestamp: Date(),
            screenState: currentScreenState,
            brightness: brightness ?? Float(UIScreen.main.brightness)
        )
        events.append(event)
        debugPrint("\(event.type) at \(formatTime(event.timestamp)) - \(event.screenState) \(formatTimers())")
    }
    
    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter.string(from: date)
    }
    
    private func updateTimersIfNeeded() {
        let now = Date()
        let elapsedTime = now.timeIntervalSince(lastUpdateTime)
        
        // Only update if significant time has passed
        if elapsedTime > 1.0 {
            switch timerState {
            case .flow:
                flowDuration += elapsedTime
            case .distraction:
                distractionDuration += elapsedTime
            case .none:
                break
            }
            
            lastUpdateTime = now
            
            // Update live activity with new durations
            updateLiveActivity()
        }
    }
    
    // MARK: - Background Task Management
    
    private func registerBackgroundTask() {
        endBackgroundTask()
        
        backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "LockedInTimer") { [weak self] in
            self?.handleBackgroundTaskExpiration()
        }
        
        isBackgroundTaskActive = backgroundTask != .invalid
        
        // Reduce from 5 seconds to 30 seconds for background saves
        if isBackgroundTaskActive {
            backgroundTaskTimer = Timer.scheduledTimer(withTimeInterval: 30.0, repeats: true) { [weak self] _ in
                self?.saveTimerState()
            }
        }
    }
    
    private func handleBackgroundTaskExpiration() {
        // Save final state before task expires
        saveTimerState()
        endBackgroundTask()
    }
    
    private func endBackgroundTask() {
        backgroundTaskTimer?.invalidate()
        backgroundTaskTimer = nil
        
        if backgroundTask != .invalid {
            UIApplication.shared.endBackgroundTask(backgroundTask)
            backgroundTask = .invalid
            isBackgroundTaskActive = false
        }
    }
    
    // MARK: - Event Handlers
    
    @objc private func handleDeviceLock(_ notification: Notification) {
        guard isInFlow, !isPaused else { 
            debugPrint("🔒 Ignoring device lock - not in active session (isInFlow: \(isInFlow), isPaused: \(isPaused))")
            return 
        }
        isDeviceLocked = true
        logEvent(type: .deviceLocked)
        setScreenState(.locked)
        registerBackgroundTask()
    }
    
    @objc private func handleDeviceUnlock(_ notification: Notification) {
        guard isInFlow, !isPaused else { 
            debugPrint("🔓 Ignoring device unlock - not in active session (isInFlow: \(isInFlow), isPaused: \(isPaused))")
            return 
        }
        isDeviceLocked = false
        logEvent(type: .deviceUnlocked)
        
        determineTimerState()
        
        if UIApplication.shared.applicationState == .active {
            setScreenState(.unlocked)
        } else {
            setScreenState(.brightWithInteraction)
        }
    }
    
    @objc private func handleAppStateChange(_ notification: Notification) {
        let now = Date()
        
        if notification.name == UIApplication.didEnterBackgroundNotification {
            backgroundEnterTime = now
            
            // Only save state and start background tasks if we're in an active session
            if isInFlow && !isPaused {
                saveTimerState() // Save current state
                registerBackgroundTask()
                determineTimerState()
            }
            
        } else if notification.name == UIApplication.willEnterForegroundNotification {
            foregroundEnterTime = now
            
            // Calculate time spent in background
            if let backgroundTime = backgroundEnterTime {
                let backgroundDuration = now.timeIntervalSince(backgroundTime)
                handleBackgroundTimeElapsed(backgroundDuration)
            }
            
            // 🔥 CRITICAL FIX: Only restore state if we're actually in a session
            if isInFlow && !isPaused {
                restoreTimerState()
                updateCalculatedDurations()
                updateLiveActivity()
            } else {
                // If no active session, ensure UserDefaults is clean
                UserDefaults.standard.removeObject(forKey: "LockedInTimerState")
                debugPrint("No active session - skipping state restoration")
            }
        }
    }
    
    private func handleBackgroundTimeElapsed(_ duration: TimeInterval) {
        // This method can be used to apply any background-specific logic
        // For example, if you want to treat background time differently
        debugPrint("App was in background for \(duration) seconds")
    }
    
    private func saveSession() {
        let newSession = SavedSession(
            id: UUID(),
            startDate: sessionStartTime ?? Date(),
            endDate: Date(),
            flowDuration: flowDuration,
            distractionDuration: distractionDuration,
            events: events
        )
        
        savedSessions.insert(newSession, at: 0)  // Add to beginning of list
        saveSessions()
    }
    
    func saveSessions() {
        if let encoded = try? JSONEncoder().encode(savedSessions) {
            UserDefaults.standard.set(encoded, forKey: "SavedSessions")
        }
    }
    
    private func loadSessions() {
        if let data = UserDefaults.standard.data(forKey: "SavedSessions"),
           let decoded = try? JSONDecoder().decode([SavedSession].self, from: data) {
            savedSessions = decoded
        }
    }
    
    func saveCurrentSession() {
        let newSession = SavedSession(
            id: UUID(),
            startDate: sessionStartTime ?? Date(),
            endDate: Date(),
            flowDuration: flowDuration,
            distractionDuration: distractionDuration,
            events: events
        )
        
        savedSessions.insert(newSession, at: 0)
        saveSessions()
    }
    
    private func startLiveActivity() {
        let attributes = TimerAttributes(name: "Locked In Session")
        let contentState = TimerAttributes.ContentState(
            isFlow: timerState == .flow,
            isPaused: isPaused
        )
        
        do {
            liveActivity = try Activity<TimerAttributes>.request(
                attributes: attributes,
                content: .init(state: contentState, staleDate: nil),
                pushType: nil
            )
        } catch {
            debugPrint("Error starting live activity: \(error.localizedDescription)")
        }
    }
    
    private func updateLiveActivity() {
        guard let activity = liveActivity else { return }
        
        let currentIsFlow = (timerState == .flow)
        let currentIsPaused = isPaused
        
        // Check if state actually changed
        if let lastIsFlow = lastLiveActivityIsFlow,
           let lastIsPaused = lastLiveActivityIsPaused,
           lastIsFlow == currentIsFlow && lastIsPaused == currentIsPaused {
            return // No change, skip update
        }
        
        // Update stored state
        lastLiveActivityIsFlow = currentIsFlow
        lastLiveActivityIsPaused = currentIsPaused
        
        Task {
            let updatedContentState = TimerAttributes.ContentState(
                isFlow: currentIsFlow,
                isPaused: currentIsPaused
            )
            
            do {
                await activity.update(
                    ActivityContent(state: updatedContentState, staleDate: nil)
                )
                debugPrint("Live activity updated: flow=\(currentIsFlow), paused=\(currentIsPaused)")
            } catch {
                debugPrint("Live activity update failed: \(error)")
            }
        }
    }
    
    private func endLiveActivity() {
        Task {
            if let activity = liveActivity {
                await activity.end(
                    ActivityContent(state: activity.content.state, staleDate: nil),
                    dismissalPolicy: .immediate
                )
                liveActivity = nil
            }
        }
    }
    
    @objc private func handleAppBecameActive(_ notification: Notification) {
        guard isInFlow, !isPaused else { return }
        
        // When app becomes active, we're definitely in flow state
        logEvent(type: .flowStart)
        setScreenState(.unlocked)
        setTimerState(.flow)  // Directly set to flow since we know we're active
    }
    
    private func createSavedSession(flowDuration: TimeInterval, distractionDuration: TimeInterval) -> SavedSession {
        SavedSession(
            id: UUID(),
            startDate: sessionStartTime ?? Date(),
            endDate: Date(),
            flowDuration: flowDuration,
            distractionDuration: distractionDuration,
            events: events
        )
    }
    
    // MARK: - State Decision Logic
    private func determineTimerState() {
        guard isInFlow, !isPaused else {
            setTimerState(.none)
            return
        }
        
        // Determine the appropriate timer state based on app state and screen state
        if UIApplication.shared.applicationState == .active {
            setTimerState(.flow)
        } else if isDeviceLocked && currentScreenState == .locked {
            setTimerState(.flow)
        } else {
            setTimerState(.distraction)
        }
    }
    
    // Add a public method for managing sessions
    func deleteSession(at indexSet: IndexSet) {
        savedSessions.remove(atOffsets: indexSet)
        saveSessions()
    }
    
    func updateSession(_ session: SavedSession) {
        if let index = savedSessions.firstIndex(where: { $0.id == session.id }) {
            savedSessions[index] = session
            saveSessions()
        }
    }
    
    private func handleError(_ error: Error) {
        Task { @MainActor in
            self.error = error
            // Optionally show error UI
        }
    }
    
    private func saveTimerState() {
        // 🔥 CRITICAL: Only save state if we're in an active session
        guard isInFlow else {
            debugPrint("Not saving timer state - no active session")
            return
        }
        
        let timerData: [String: Any] = [
            "isInFlow": isInFlow,
            "timerState": timerState.rawValue,
            "flowStartTime": flowStartTime?.timeIntervalSince1970 ?? 0,
            "distractionStartTime": distractionStartTime?.timeIntervalSince1970 ?? 0,
            "accumulatedFlowTime": accumulatedFlowTime,
            "accumulatedDistractionTime": accumulatedDistractionTime,
            "sessionStartTime": sessionStartTime?.timeIntervalSince1970 ?? 0,
            "isPaused": isPaused,
            "pauseStartTime": pauseStartTime?.timeIntervalSince1970 ?? 0,
            "lastSaved": Date().timeIntervalSince1970 // Add timestamp for validation
        ]
        UserDefaults.standard.set(timerData, forKey: "LockedInTimerState")
        debugPrint("💾 Timer state saved")
    }
    
    private func restoreTimerState() {
        guard let timerData = UserDefaults.standard.dictionary(forKey: "LockedInTimerState") else { 
            debugPrint("No timer state to restore")
            return 
        }
        
        // 🔥 CRITICAL: Only restore if UserDefaults indicates an active session
        let savedIsInFlow = timerData["isInFlow"] as? Bool ?? false
        let savedIsPaused = timerData["isPaused"] as? Bool ?? false
        
        guard savedIsInFlow else {
            debugPrint("Stored state shows no active session - clearing UserDefaults")
            UserDefaults.standard.removeObject(forKey: "LockedInTimerState")
            return
        }
        
        // 🔥 CRITICAL: Validate timestamp freshness (don't restore very old sessions)
        if let sessionStartTimestamp = timerData["sessionStartTime"] as? TimeInterval, sessionStartTimestamp > 0 {
            let sessionStartDate = Date(timeIntervalSince1970: sessionStartTimestamp)
            let hoursSinceStart = Date().timeIntervalSince(sessionStartDate) / 3600
            
            // If session is more than 24 hours old, don't restore it
            if hoursSinceStart > 24 {
                debugPrint("Session too old (\(hoursSinceStart) hours) - not restoring")
                UserDefaults.standard.removeObject(forKey: "LockedInTimerState")
                return
            }
        }
        
        debugPrint("Restoring valid session state")
        
        // Only restore if current state matches stored state
        if isInFlow == savedIsInFlow && isPaused == savedIsPaused {
            accumulatedFlowTime = timerData["accumulatedFlowTime"] as? TimeInterval ?? 0
            accumulatedDistractionTime = timerData["accumulatedDistractionTime"] as? TimeInterval ?? 0
            
            if let sessionStartTimestamp = timerData["sessionStartTime"] as? TimeInterval, sessionStartTimestamp > 0 {
                sessionStartTime = Date(timeIntervalSince1970: sessionStartTimestamp)
            }
            
            if let pauseTimestamp = timerData["pauseStartTime"] as? TimeInterval, pauseTimestamp > 0 {
                pauseStartTime = Date(timeIntervalSince1970: pauseTimestamp)
            }
            
            if let flowTimestamp = timerData["flowStartTime"] as? TimeInterval, flowTimestamp > 0 {
                flowStartTime = Date(timeIntervalSince1970: flowTimestamp)
            }
            
            if let distractionTimestamp = timerData["distractionStartTime"] as? TimeInterval, distractionTimestamp > 0 {
                distractionStartTime = Date(timeIntervalSince1970: distractionTimestamp)
            }
            
            if let timerStateRaw = timerData["timerState"] as? String {
                timerState = TimerState(rawValue: timerStateRaw) ?? .none
            }
            
            debugPrint("State restored successfully")
        } else {
            debugPrint("Current state doesn't match stored state - clearing UserDefaults")
            UserDefaults.standard.removeObject(forKey: "LockedInTimerState")
        }
    }
    
    private func restartObserversAndMonitoring() {
        // Don't remove observers - they should already be set up in init()
        // Just restart motion detection and timer
        
        // Restart motion detection (don't recreate, just restart)
        setupMotionDetection()
        
        // Make sure timer is running
        if timerCancellable == nil {
            setupTimer()
        }
        
        debugPrint("Restarted monitoring systems")
    }
    
    func getFinalSessionData() -> (flowDuration: TimeInterval, distractionDuration: TimeInterval, events: [LockedInEvent]) {
        // Update durations to get the most current values
        updateCalculatedDurations()
        
        // Return the current session data
        return (
            flowDuration: flowDuration,
            distractionDuration: distractionDuration,
            events: events
        )
    }
    
    private func updateLiveActivityIfNeeded() {
        let now = Date()
        let currentState = (isFlow: timerState == .flow, isPaused: isPaused)
        
        // Check if enough time has passed OR if state changed
        let timeThresholdMet = now.timeIntervalSince(lastLiveActivityUpdateTime) >= 10
        let stateChanged = lastLiveActivityIsFlow == nil || 
                          lastLiveActivityIsFlow! != currentState.isFlow || 
                          lastLiveActivityIsPaused! != currentState.isPaused
        
        if timeThresholdMet || stateChanged {
            updateLiveActivity()
            lastLiveActivityUpdateTime = now
            lastLiveActivityIsFlow = currentState.isFlow
            lastLiveActivityIsPaused = currentState.isPaused
        }
    }
}

// Example extension for a "locked" check, though you may already have this:
private extension UIDevice {
    var isLocked: Bool {
        return UIApplication.shared.isProtectedDataAvailable == false
    }
}

enum LockedInError: LocalizedError {
    case sessionAlreadyRunning
    case deviceActivityAuthorizationFailed
    case monitoringFailed
    
    var errorDescription: String? {
        switch self {
        case .sessionAlreadyRunning:
            return "A session is already in progress"
        case .deviceActivityAuthorizationFailed:
            return "Failed to get authorization for activity monitoring"
        case .monitoringFailed:
            return "Failed to start activity monitoring"
        }
    }
}
