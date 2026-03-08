//
//  Attributes.swift
//  Locked In
//
//  Created by Rehaan Kaul on 1/9/25.
//

import Foundation
import ActivityKit

struct TimerAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var isFlow: Bool
        var isPaused: Bool
        var startDate: Date
    }
    
    var name: String
}
