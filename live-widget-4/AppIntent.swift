//
//  AppIntent.swift
//  live-widget-4
//
//  Created by Rehaan Kaul on 1/9/25.
//

import WidgetKit
import AppIntents

struct TimerConfiguration: ControlConfigurationIntent {
    static let title: LocalizedStringResource = "Timer Name Configuration"

    @Parameter(title: "Timer Name", default: "Timer")
    var timerName: String
}

struct StartTimerIntent: SetValueIntent {
    static let title: LocalizedStringResource = "Start a timer"

    @Parameter(title: "Timer Name")
    var name: String

    @Parameter(title: "Timer is running")
    var value: Bool

    init() {}

    init(_ name: String) {
        self.name = name
    }

    func perform() async throws -> some IntentResult {
        // TODO: Implement App Group UserDefaults communication with main app
        // For now, this is a placeholder that will be connected later
        return .result()
    }
}
