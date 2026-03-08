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
                // Icon with animation
                Image(systemName: context.state.isPaused ? "pause.circle.fill" : 
                      (context.state.isFlow ? "checkmark.circle.fill" : "exclamationmark.circle.fill"))
                    .foregroundStyle(context.state.isPaused ? Color(.systemGray) :
                                   (context.state.isFlow ? Color(.systemIndigo) : Color(.systemOrange)))
                    .font(.title2)
                
                // State text
                Text(context.state.isPaused ? "Paused" : 
                     (context.state.isFlow ? "Locked in" : "Distracted"))
                    .font(.headline)
                    .foregroundStyle(context.state.isPaused ? .primary :
                                   (context.state.isFlow ? Color(.systemIndigo) : Color(.systemOrange)))
                
                Spacer()
                
                // Status indicator dot
                Circle()
                    .fill(context.state.isPaused ? Color(.systemGray) :
                          (context.state.isFlow ? Color(.systemIndigo) : Color(.systemOrange)))
                    .frame(width: 12, height: 12)
                    .opacity(context.state.isPaused ? 0.6 : 1.0)
            }
            .padding()
            .activityBackgroundTint(context.state.isPaused ? Color(.systemGray3).opacity(0.3) :
                                   (context.state.isFlow ? Color(red: 61/255, green: 0, blue: 105/255).opacity(0.5) : Color(.systemOrange).opacity(0.3)))
            .frame(maxWidth: .infinity)
        } dynamicIsland: { context in
            DynamicIsland {
                // Expanded UI
                DynamicIslandExpandedRegion(.center) {
                    VStack(spacing: 12) {
                        HStack {
                            Image(systemName: context.state.isPaused ? "pause.circle.fill" :
                                  (context.state.isFlow ? "checkmark.circle.fill" : "exclamationmark.circle.fill"))
                                .foregroundStyle(context.state.isPaused ? Color(.systemGray) :
                                               (context.state.isFlow ? Color(.systemIndigo) : Color(.systemOrange)))
                                .symbolEffect(.bounce, options: .repeat(2), value: context.state.isFlow)
                                .font(.title2)
                            
                            Text(context.state.isPaused ? "Paused" :
                                 (context.state.isFlow ? "Locked in" : "Distracted"))
                                .font(.headline)
                                .foregroundStyle(context.state.isPaused ? .primary :
                                               (context.state.isFlow ? Color(.systemIndigo) : Color(.systemOrange)))
                        }
                        
                        // Optional: Add a subtle pulse animation for active states
                        if !context.state.isPaused {
                            Circle()
                                .fill(context.state.isFlow ? Color(.systemIndigo) : Color(.systemOrange))
                                .frame(width: 8, height: 8)
                                .scaleEffect(context.state.isFlow ? 1.2 : 1.0)
                                .animation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true), value: context.state.isFlow)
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
                // State indicator
                HStack(spacing: 4) {
                    Text(context.state.isPaused ? "⏸️" :
                         (context.state.isFlow ? "🎯" : "⚠️"))
                        .font(.caption)
                    
                    Circle()
                        .fill(context.state.isPaused ? Color(.systemGray) :
                              (context.state.isFlow ? Color(.systemIndigo) : Color(.systemOrange)))
                        .frame(width: 6, height: 6)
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

// Update preview helpers
extension TimerAttributes {
    static var previewAttributes: TimerAttributes {
        TimerAttributes(name: "Preview Session")
    }
    
    static var previewContentState: TimerAttributes.ContentState {
        TimerAttributes.ContentState(
            isFlow: true,
            isPaused: false
        )
    }
}

#Preview("Notification", as: .content, using: TimerAttributes.previewAttributes) {
   LockedInLiveActivity()
} contentStates: {
    TimerAttributes.previewContentState
    TimerAttributes.ContentState(
        isFlow: false,
        isPaused: false
    )
    TimerAttributes.ContentState(
        isFlow: true,
        isPaused: true
    )
}
