import Foundation

// MARK: - Screen State
enum ScreenState: String, Codable {
    case locked
    case timedOut
    case brightNoInteraction
    case brightWithInteraction
    case unlocked
}

// MARK: - Event Types
enum LockedInEventType: String, Codable {
    case sessionStart
    case sessionEnd
    case flowStart
    case distractionStart
    case phonePickedUp
    case phonePutDown
    case screenBright
    case screenDim
    case deviceLocked
    case deviceUnlocked
    case flowPaused
    case flowResumed
}

// MARK: - Event Model
struct LockedInEvent: Identifiable, Codable {
    var id: UUID
    let type: LockedInEventType
    let timestamp: Date
    let screenState: ScreenState
    let brightness: Float?
}

// MARK: - App Usage Data
struct AppUsageData: Identifiable {
    let id = UUID()
    let appName: String
    let duration: TimeInterval
}

// MARK: - Saved Session
struct SavedSession: Identifiable, Codable {
    let id: UUID
    let startDate: Date
    let endDate: Date
    let flowDuration: TimeInterval
    let distractionDuration: TimeInterval
    let events: [LockedInEvent]
} 