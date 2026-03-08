import SwiftUI

struct SessionSummaryView: View {
    let events: [LockedInEvent]
    let totalFlowDuration: TimeInterval
    let totalDistractionDuration: TimeInterval
    let lockedInManager: LockedInManager
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 32) {
                    // Summary Stats
                    VStack(spacing: 24) {
                        SummaryStatView(
                            title: "Total Flow Time",
                            duration: totalFlowDuration,
                            color: Color(.systemIndigo)
                        )
                        
                        SummaryStatView(
                            title: "Total Distraction Time",
                            duration: totalDistractionDuration,
                            color: Color(.systemGray)
                        )
                    }
                    .padding(.top)
                    
                    // Timeline
                    if !events.isEmpty {
                        VStack(alignment: .leading, spacing: 16) {
                            Text("Timeline")
                                .font(.headline)
                                .foregroundStyle(.secondary)
                            
                            ForEach(events) { event in
                                TimelineEventRow(event: event)
                            }
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Session Summary")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}

struct SummaryStatView: View {
    let title: String
    let duration: TimeInterval
    let color: Color
    
    var body: some View {
        VStack(spacing: 8) {
            Text(timeString(from: duration))
                .font(.system(size: 44, weight: .light, design: .rounded))
                .foregroundStyle(color)
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }
    
    private func timeString(from timeInterval: TimeInterval) -> String {
        let hours = Int(timeInterval) / 3600
        let minutes = Int(timeInterval) / 60 % 60
        let seconds = Int(timeInterval) % 60
        return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
    }
}

struct TimelineEventRow: View {
    let event: LockedInEvent
    
    var body: some View {
        HStack {
            Image(systemName: event.type.iconName)
                .foregroundStyle(event.type.color)
                .frame(width: 24)
            
            Text(event.type.description)
                .font(.subheadline)
            
            Spacer()
            
            Text(formattedTime(event.timestamp))
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }
    
    private func formattedTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

extension LockedInEventType {
    var iconName: String {
        switch self {
        case .sessionStart: return "play.fill"
        case .flowPaused: return "pause.fill"
        case .flowResumed: return "play.fill"
        case .sessionEnd: return "stop.fill"
        case .distractionStart: return "bell.slash.fill"
        case .flowStart: return "checkmark.circle.fill"
        case .phonePickedUp: return "iphone.gen3"
        case .phonePutDown: return "iphone.gen3.slash"
        case .screenBright: return "sun.max.fill"
        case .screenDim: return "sun.min.fill"
        case .deviceLocked: return "lock.fill"
        case .deviceUnlocked: return "lock.open.fill"
        }
    }
    
    var color: Color {
        switch self {
        case .sessionStart, .flowStart, .flowResumed, .phonePutDown, .screenDim, .deviceLocked:
            return Color(.systemGreen)
        case .flowPaused, .distractionStart, .phonePickedUp, .screenBright:
            return Color(.systemOrange)
        case .sessionEnd, .deviceUnlocked:
            return Color(.systemRed)
        }
    }
    
    var description: String {
        switch self {
        case .sessionStart: return "Session Started"
        case .sessionEnd: return "Session Ended"
        case .flowStart: return "Flow Started"
        case .distractionStart: return "Distraction Started"
        case .phonePickedUp: return "Phone Picked Up"
        case .phonePutDown: return "Phone Put Down"
        case .screenBright: return "Screen Brightened"
        case .screenDim: return "Screen Dimmed"
        case .deviceLocked: return "Device Locked"
        case .deviceUnlocked: return "Device Unlocked"
        case .flowPaused: return "Flow Paused"
        case .flowResumed: return "Flow Resumed"
        }
    }
} 