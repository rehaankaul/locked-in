//
//  live_widget_4Control.swift
//  live-widget-4
//
//  Created by Rehaan Kaul on 1/9/25.
//

import AppIntents
import SwiftUI
import WidgetKit

struct live_widget_4Control: ControlWidget {
    static let kind: String = "com.wednesdaydev.LockedIn.live-widget-4"

    var body: some ControlWidgetConfiguration {
        AppIntentControlConfiguration(
            kind: Self.kind,
            provider: ControlValueProvider()
        ) { value in
            ControlWidgetToggle(
                "Start Timer",
                isOn: value.isRunning,
                action: StartTimerIntent(value.name)
            ) { isRunning in
                Label(isRunning ? "On" : "Off", systemImage: "timer")
            }
        }
        .displayName("Timer")
        .description("Control your Locked In focus timer.")
    }
}

extension live_widget_4Control {
    struct Value {
        var isRunning: Bool
        var name: String
    }

    struct ControlValueProvider: AppIntentControlValueProvider {
        func previewValue(configuration: TimerConfiguration) -> Value {
            live_widget_4Control.Value(isRunning: false, name: configuration.timerName)
        }

        func currentValue(configuration: TimerConfiguration) async throws -> Value {
            // Read actual state from UserDefaults (shared via App Group in future)
            let isRunning = UserDefaults.standard.dictionary(forKey: "LockedInTimerState")?["isInFlow"] as? Bool ?? false
            return live_widget_4Control.Value(isRunning: isRunning, name: configuration.timerName)
        }
    }
}
