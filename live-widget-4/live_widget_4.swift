//
//  live_widget_4.swift
//  live-widget-4
//
//  Created by Rehaan Kaul on 1/9/25.
//

import WidgetKit
import SwiftUI

struct SessionProvider: TimelineProvider {
    func placeholder(in context: Context) -> SessionEntry {
        SessionEntry(date: Date(), flowDuration: 3600, distractionDuration: 600, sessionDate: Date())
    }

    func getSnapshot(in context: Context, completion: @escaping (SessionEntry) -> Void) {
        let entry = loadLatestSession() ?? SessionEntry(date: Date(), flowDuration: 3600, distractionDuration: 600, sessionDate: Date())
        completion(entry)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SessionEntry>) -> Void) {
        let entry = loadLatestSession() ?? SessionEntry(date: Date(), flowDuration: 0, distractionDuration: 0, sessionDate: nil)
        let timeline = Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(3600)))
        completion(timeline)
    }

    private func loadLatestSession() -> SessionEntry? {
        guard let data = UserDefaults.standard.data(forKey: "SavedSessions"),
              let sessions = try? JSONDecoder().decode([WidgetSavedSession].self, from: data),
              let latest = sessions.first else {
            return nil
        }

        return SessionEntry(
            date: Date(),
            flowDuration: latest.flowDuration,
            distractionDuration: latest.distractionDuration,
            sessionDate: latest.startDate
        )
    }
}

struct WidgetSavedSession: Codable {
    let id: UUID
    let startDate: Date
    let endDate: Date
    let flowDuration: TimeInterval
    let distractionDuration: TimeInterval
}

struct SessionEntry: TimelineEntry {
    let date: Date
    let flowDuration: TimeInterval
    let distractionDuration: TimeInterval
    let sessionDate: Date?
}

struct LastSessionWidgetView: View {
    var entry: SessionEntry

    private var flowPercentage: Double {
        let total = entry.flowDuration + entry.distractionDuration
        guard total > 0 else { return 0 }
        return entry.flowDuration / total
    }

    private func formatDuration(_ duration: TimeInterval) -> String {
        let hours = Int(duration) / 3600
        let minutes = Int(duration) / 60 % 60
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes)m"
        }
    }

    var body: some View {
        if entry.sessionDate == nil && entry.flowDuration == 0 {
            // No sessions yet
            VStack(spacing: 8) {
                Image(systemName: "timer")
                    .font(.title2)
                    .foregroundStyle(Color(.systemIndigo))
                Text("No sessions yet")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("Tap to start")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        } else {
            VStack(alignment: .leading, spacing: 6) {
                // Header
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Color(.systemIndigo))
                    Text("Last Session")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                // Flow percentage
                Text("\(Int(flowPercentage * 100))%")
                    .font(.system(size: 32, weight: .light, design: .rounded))
                    .foregroundStyle(Color(.systemIndigo))

                Text("focused")
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                Spacer()

                // Duration breakdown
                HStack(spacing: 12) {
                    Label(formatDuration(entry.flowDuration), systemImage: "clock")
                        .font(.caption2)
                        .foregroundStyle(Color(.systemIndigo))

                    Label(formatDuration(entry.distractionDuration), systemImage: "bell.slash")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

struct LastSessionWidget: Widget {
    let kind: String = "LastSessionWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SessionProvider()) { entry in
            LastSessionWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Last Session")
        .description("Shows your most recent focus session stats.")
        .supportedFamilies([.systemSmall])
    }
}

#Preview(as: .systemSmall) {
    LastSessionWidget()
} timeline: {
    SessionEntry(date: .now, flowDuration: 5400, distractionDuration: 600, sessionDate: Date())
    SessionEntry(date: .now, flowDuration: 0, distractionDuration: 0, sessionDate: nil)
}
