import SwiftUI
import Charts

struct LockedInResultsView: View {
    let flowEvents: [LockedInEvent]
    let totalFlowDuration: TimeInterval
    let totalDistractionDuration: TimeInterval
    
    @Environment(\.dismiss) private var dismiss
    
    // Simplified time formatter
    private let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter
    }()
    
    // Break down the chart data processing into smaller functions
    private func isStateChange(_ event: LockedInEvent) -> Bool {
        return event.type == .flowStart || 
               event.type == .flowResumed ||
               event.type == .distractionStart || 
               event.type == .flowPaused
    }

    private func getStateType(_ event: LockedInEvent) -> Bool {
        return event.type == .flowStart || event.type == .flowResumed
    }

    // Simplified chart data computation
    private var chartData: [(Date, Date, Bool)] {
        var result: [(Date, Date, Bool)] = []
        
        for index in flowEvents.indices.dropLast() {
            let event = flowEvents[index]
            let nextEvent = flowEvents[index + 1]
            
            if isStateChange(event) {
                let isLockedIn = getStateType(event)
                result.append((event.timestamp, nextEvent.timestamp, isLockedIn))
            }
        }
        
        return result
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 40) {
                    // Flow percentage circle
                    ZStack {
                        // Background circle
                        Circle()
                            .stroke(.quaternary, lineWidth: 8)
                        
                        // Progress circle
                        Circle()
                            .trim(from: 0, to: flowPercentage)
                            .stroke(
                                Color(.systemIndigo).opacity(0.8),
                                style: StrokeStyle(
                                    lineWidth: 8,
                                    lineCap: .round
                                )
                            )
                            .rotationEffect(.degrees(-90))
                        
                        // Percentage text
                        VStack(spacing: 4) {
                            Text("\(Int(flowPercentage * 100))%")
                                .font(.system(size: 44, weight: .light))
                            Text("Locked in")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(width: 180, height: 180)
                    .padding(.top, 20)
                    
                    // Duration stats
                    VStack(spacing: 24) {
                        StatView(
                            title: "Time Locked in",
                            value: formatDuration(totalFlowDuration),
                            color: Color(.systemIndigo),
                            titleStyle: .headline
                        )
                        
                        StatView(
                            title: "Time Distracted",
                            value: formatDuration(totalDistractionDuration),
                            color: Color(.systemGray),
                            titleStyle: .headline
                        )
                    }
                    .padding(.horizontal, 24)
                    
                    // Timeline
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Timeline")
                            .font(.headline)
                            .foregroundStyle(.primary)
                            .padding(.horizontal, 24)
                        
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(flowEvents) { event in
                                    VStack(alignment: .leading, spacing: 6) {
                                        // Event icon and type
                                        HStack(spacing: 6) {
                                            Image(systemName: iconForEvent(event.type))
                                                .foregroundStyle(colorForEvent(event.type))
                                            Text(titleForEvent(event.type))
                                                .font(.subheadline)
                                                .foregroundStyle(.secondary)
                                        }
                                        
                                        // Time
                                        Text(timeFormatter.string(from: event.timestamp))
                                            .font(.caption)
                                            .foregroundStyle(.tertiary)
                                    }
                                    .padding(.vertical, 12)
                                    .padding(.horizontal, 16)
                                    .background {
                                        RoundedRectangle(cornerRadius: 12)
                                            .fill(.ultraThinMaterial)
                                    }
                                }
                            }
                            .padding(.horizontal, 24)
                        }
                    }
                    .padding(.top, 8)
                }
                .padding(.bottom, 40)
            }
            .navigationTitle("Session Summary")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: { dismiss() }) {
                        Image(systemName: "xmark.circle")
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
    
    private var flowPercentage: Double {
        let total = totalFlowDuration + totalDistractionDuration
        guard total > 0 else { return 0 }
        return totalFlowDuration / total
    }
    
    private func iconForEvent(_ type: LockedInEventType) -> String {
        switch type {
        case .flowStart, .flowResumed:
            return "play.circle.fill"
        case .distractionStart, .flowPaused:
            return "pause.circle.fill"
        case .deviceLocked:
            return "lock.circle.fill"
        case .deviceUnlocked:
            return "lock.open.fill"
        case .sessionStart:
            return "timer.circle.fill"
        case .sessionEnd:
            return "checkmark.circle.fill"
        default:
            return "circle.fill"
        }
    }
    
    private func colorForEvent(_ type: LockedInEventType) -> Color {
        switch type {
        case .flowStart, .flowResumed:
            return Color(.systemIndigo)
        case .distractionStart, .flowPaused:
            return Color(.systemGray)
        case .sessionStart:
            return Color(.systemGreen)
        case .sessionEnd:
            return Color(.systemBlue)
        default:
            return Color(.systemGray2)
        }
    }
    
    private func titleForEvent(_ type: LockedInEventType) -> String {
        switch type {
        case .flowStart:
            return "Started Focus"
        case .flowResumed:
            return "Resumed Focus"
        case .distractionStart:
            return "Distraction"
        case .flowPaused:
            return "Paused"
        case .deviceLocked:
            return "Phone Locked"
        case .deviceUnlocked:
            return "Phone Unlocked"
        case .sessionStart:
            return "Session Started"
        case .sessionEnd:
            return "Session Ended"
        default:
            return type.rawValue.capitalized
        }
    }
}

struct StatView: View {
    let title: String
    let value: String
    let color: Color
    var titleStyle: Font = .headline
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(titleStyle)
                .foregroundStyle(.primary)
            Text(value)
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(color.opacity(0.8))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private func formatDuration(_ duration: TimeInterval) -> String {
    let hours = Int(duration) / 3600
    let minutes = Int(duration) / 60 % 60
    let seconds = Int(duration) % 60
    
    if hours > 0 {
        return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
    } else if minutes > 0 {
        return String(format: "%02d:%02d", minutes, seconds)
    } else {
        return String(format: "%02ds", seconds)
    }
} 

