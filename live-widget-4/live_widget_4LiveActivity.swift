//
//  live_widget_4LiveActivity.swift
//  live-widget-4
//
//  Created by Rehaan Kaul on 1/9/25.
//

import ActivityKit
import WidgetKit
import SwiftUI

struct LockedInLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TimerAttributes.self) { context in
            // Lock screen/banner UI
            HStack {
                Image(systemName: context.state.isPaused ? "pause.circle.fill" :
                      (context.state.isFlow ? "checkmark.circle.fill" : "exclamationmark.circle.fill"))
                    .foregroundStyle(context.state.isPaused ? Color(.systemGray) :
                                   (context.state.isFlow ? Color(.systemIndigo) : Color(.systemOrange)))
                    .font(.title2)

                Text(context.state.isPaused ? "Paused" :
                     (context.state.isFlow ? "Locked In" : "Distracted"))
                    .font(.headline)
                    .foregroundStyle(context.state.isPaused ? .primary :
                                   (context.state.isFlow ? Color(.systemIndigo) : Color(.systemOrange)))

                Spacer()

                if !context.state.isPaused {
                    Text(context.state.startDate, style: .timer)
                        .font(.system(.title3, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.9))
                }
            }
            .padding()
            .activityBackgroundTint(context.state.isPaused ? Color(.systemGray3).opacity(0.3) :
                                   (context.state.isFlow ? Color(red: 61/255, green: 0, blue: 105/255).opacity(0.5) : Color(.systemOrange).opacity(0.3)))
            .frame(maxWidth: .infinity)
        } dynamicIsland: { context in
            DynamicIsland {
                // Expanded UI
                DynamicIslandExpandedRegion(.center) {
                    VStack(spacing: 8) {
                        HStack {
                            Image(systemName: context.state.isPaused ? "pause.circle.fill" :
                                  (context.state.isFlow ? "checkmark.circle.fill" : "exclamationmark.circle.fill"))
                                .foregroundStyle(context.state.isPaused ? Color(.systemGray) :
                                               (context.state.isFlow ? Color(.systemIndigo) : Color(.systemOrange)))
                                .font(.title2)

                            Text(context.state.isPaused ? "Paused" :
                                 (context.state.isFlow ? "Locked In" : "Distracted"))
                                .font(.headline)
                                .foregroundStyle(context.state.isPaused ? .primary :
                                               (context.state.isFlow ? Color(.systemIndigo) : Color(.systemOrange)))
                        }

                        if !context.state.isPaused {
                            Text(context.state.startDate, style: .timer)
                                .font(.system(.title2, design: .monospaced))
                                .foregroundStyle(.white)
                        }
                    }
                    .padding(.top, 4)
                }
                
            } compactLeading: {
                // Icon
                Image(systemName: context.state.isPaused ? "pause.circle.fill" :
                      (context.state.isFlow ? "checkmark.circle.fill" : "exclamationmark.circle.fill"))
                    .foregroundStyle(context.state.isPaused ? Color(.systemGray) :
                                   (context.state.isFlow ? Color(.systemIndigo) : Color(.systemOrange)))
                    .symbolEffect(.bounce, options: .repeat(2), value: context.state.isFlow)
            } compactTrailing: {
                if !context.state.isPaused {
                    Text(context.state.startDate, style: .timer)
                        .font(.system(.caption, design: .monospaced))
                        .frame(minWidth: 40)
                } else {
                    Image(systemName: "pause.fill")
                        .foregroundStyle(Color(.systemGray))
                }
            } minimal: {
                // Minimal UI - just the icon
                Image(systemName: context.state.isPaused ? "pause.circle.fill" :
                      (context.state.isFlow ? "checkmark.circle.fill" : "exclamationmark.circle.fill"))
                    .foregroundStyle(context.state.isPaused ? Color(.systemGray) :
                                   (context.state.isFlow ? Color(.systemIndigo) : Color(.systemOrange)))
                    .contentTransition(.symbolEffect(.replace.downUp))
            }
        }
    }
}

extension TimerAttributes {
    static var previewAttributes: TimerAttributes {
        TimerAttributes(name: "Preview Session")
    }

    static var previewContentState: TimerAttributes.ContentState {
        TimerAttributes.ContentState(
            isFlow: true,
            isPaused: false,
            startDate: Date()
        )
    }
}

#Preview("Notification", as: .content, using: TimerAttributes.previewAttributes) {
   LockedInLiveActivity()
} contentStates: {
    TimerAttributes.previewContentState
    TimerAttributes.ContentState(
        isFlow: false,
        isPaused: false,
        startDate: Date()
    )
    TimerAttributes.ContentState(
        isFlow: true,
        isPaused: true,
        startDate: Date()
    )
}
