//
//  ContentView.swift
//  Locked In
//
//  Created by Rehaan Kaul on 1/6/25.
//

import SwiftUI

@MainActor
struct ContentView: View {
    @StateObject private var lockedInManager = LockedInManager()
    @State private var showingResults = false
    @State private var showingHistory = false
    @GestureState private var dragOffset = CGSize.zero
    
    // Constants for gesture animation
    private let dragThreshold: CGFloat = 50
    private let maxDragDistance: CGFloat = UIScreen.main.bounds.height * 0.25
    private let minOpacity: Double = 0.0
    private let maxOpacity: Double = 0.9
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                Color(.systemBackground)
                    .ignoresSafeArea()
                
                VStack(spacing: 40) {
                    Spacer()
                    
                    // Merged Play Button + State Indicator
                    Button(action: {
                        if !lockedInManager.isInFlow {
                            Task { @MainActor in
                                try? await lockedInManager.startSession()
                            }
                        } else {
                            lockedInManager.togglePause()
                        }
                    }) {
                        ZStack {
                            // Outer ring - state indicator
                            Circle()
                                .stroke(stateColor, lineWidth: 6)
                                .frame(width: 160, height: 160)
                                .opacity(lockedInManager.isInFlow ? 1.0 : 0.3)
                            
                            // Pulsing background for active states
                            if lockedInManager.isInFlow && !lockedInManager.isPaused {
                                Circle()
                                    .fill(stateColor.opacity(0.1))
                                    .frame(width: 160, height: 160)
                                    .scaleEffect(1.0)
                                    .animation(
                                        .easeInOut(duration: 2.0)
                                        .repeatForever(autoreverses: true),
                                        value: lockedInManager.timerState
                                    )
                            }
                            
                            // Inner button area
                            Circle()
                                .fill(.ultraThinMaterial)
                                .frame(width: 140, height: 140)
                            
                            // Content based on state
                            VStack(spacing: 8) {
                                // Main icon
                                Image(systemName: mainIcon)
                                    .font(.system(size: 36, weight: .medium))
                                    .foregroundStyle(iconColor)
                                    .symbolEffect(.bounce, options: .repeat(2), value: lockedInManager.timerState)
                                
                                // State text
                                Text(stateText)
                                    .font(.headline)
                                    .fontWeight(.medium)
                                    .foregroundStyle(textColor)
                                
                                // Subtle action hint
                                if !lockedInManager.isInFlow {
                                    Text("Tap to start")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary.opacity(0.7))
                                }
                            }
                        }
                    }
                    .buttonStyle(PressedButtonStyle())
                    .scaleEffect(lockedInManager.isPaused ? 0.95 : 1.0)
                    .animation(.easeInOut(duration: 0.3), value: lockedInManager.isPaused)
                    
                    Spacer()
                    
                    // Instructions
                    VStack(spacing: 8) {
                        if lockedInManager.isInFlow {
                            Text(dragInstructions)
                                .font(.caption2)
                                .foregroundStyle(.secondary.opacity(0.6))
                                .transition(.opacity)
                        }
                        
                        if !lockedInManager.isInFlow {
                            Text("⌃")
                                .font(.caption2)
                                .foregroundStyle(.secondary.opacity(0.6))
                        }
                    }
                    .padding(.bottom, 8)
                }
                .padding()
                
                // Interactive overlay for ending session
                if lockedInManager.isInFlow && dragOffset.height > 0 {
                    ZStack(alignment: .bottom) {
                        Color(.systemIndigo)
                            .opacity(calculateOverlayOpacity())
                            .ignoresSafeArea()
                        
                        VStack(spacing: 12) {
                            Image(systemName: "chevron.up")
                                .font(.title2)
                                .foregroundColor(.white)
                                .opacity(0.8)
                                .rotationEffect(.degrees(180))
                            
                            Text("Release to end session")
                                .font(.headline)
                                .foregroundColor(.white)
                                .opacity(calculateOverlayOpacity())
                        }
                        .padding(.bottom, 40)
                        .offset(y: -dragOffset.height * 0.2)
                    }
                    .transition(.opacity)
                }
            }
            .gesture(
                DragGesture()
                    .updating($dragOffset) { value, state, _ in
                        if lockedInManager.isInFlow && value.translation.height > 0 {
                            state = value.translation
                        }
                    }
                    .onEnded { value in
                        if lockedInManager.isInFlow && value.translation.height > 0 {
                            let progress = value.translation.height / maxDragDistance
                            if progress >= 0.5 {
                                Task { @MainActor in
                                    try? await lockedInManager.endSession()
                                    showingResults = true
                                }
                            }
                        } else if !lockedInManager.isInFlow && value.translation.height < -50 {
                            showingHistory = true
                        }
                    }
            )
        }
        .sheet(isPresented: $showingHistory) {
            SessionHistoryView(sessions: $lockedInManager.savedSessions)
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showingResults) {
            SessionSummaryView(
                events: lockedInManager.lastSessionEvents,
                totalFlowDuration: lockedInManager.lastSessionFlowDuration,
                totalDistractionDuration: lockedInManager.lastSessionDistractionDuration,
                lockedInManager: lockedInManager
            )
        }
    }
    
    // MARK: - Computed Properties for Merged Button
    
    private var stateColor: Color {
        if !lockedInManager.isInFlow {
            return Color(.systemGray3)
        } else if lockedInManager.isPaused {
            return Color(.systemGray)
        } else {
            switch lockedInManager.timerState {
            case .flow:
                return Color(.systemIndigo)
            case .distraction:
                return Color(.systemOrange)
            case .none:
                return Color(.systemGray)
            }
        }
    }
    
    private var iconColor: Color {
        if !lockedInManager.isInFlow {
            return Color(.systemIndigo)
        } else {
            return stateColor
        }
    }
    
    private var textColor: Color {
        if !lockedInManager.isInFlow {
            return Color(.label)
        } else {
            return stateColor
        }
    }
    
    private var mainIcon: String {
        if !lockedInManager.isInFlow {
            return "play.fill"
        } else if lockedInManager.isPaused {
            return "play.fill"
        } else {
            switch lockedInManager.timerState {
            case .flow:
                return "checkmark.circle.fill"
            case .distraction:
                return "exclamationmark.triangle.fill"
            case .none:
                return "pause.fill"
            }
        }
    }
    
    private var stateText: String {
        if !lockedInManager.isInFlow {
            return "Start Session"
        } else if lockedInManager.isPaused {
            return "Paused"
        } else {
            switch lockedInManager.timerState {
            case .flow:
                return "Locked In"
            case .distraction:
                return "Distracted"
            case .none:
                return "Ready"
            }
        }
    }
    
    private var dragInstructions: String {
        if dragProgress >= 0.95 {
            return ""
        }
        return "• swipe down to end •"
    }
    
    // MARK: - Helper Functions
    
    private var dragProgress: Double {
        min(dragOffset.height / maxDragDistance, 1.0)
    }
    
    private func calculateOverlayOpacity() -> Double {
        let progress = dragOffset.height / maxDragDistance
        return min(maxOpacity, progress * 1.2)
    }
}

// Custom button style for the merged button
struct PressedButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

#Preview {
    ContentView()
}
