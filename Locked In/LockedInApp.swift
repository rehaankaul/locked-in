//
//  LockedInApp.swift
//  Locked In
//
//  Created by Rehaan Kaul on 1/6/25.
//

import SwiftUI

@main
struct LockedInApp: App {
    @StateObject private var lockedInManager = LockedInManager()
    
    var body: some Scene {
        WindowGroup {
            NavigationView {
                ContentView()
                    .environmentObject(lockedInManager)
            }
        }
    }
}
