//
//  What_Day__WatchApp.swift
//  What Day? Watch Watch App
//
//  Created by Pieter Yoshua Natanael on 14/05/24.
//

import SwiftUI
import AppIntents
import WidgetKit

@main
struct What_Day__Watch_Watch_AppApp: App {
    @Environment(\.scenePhase) private var scenePhase

    init() {
        SharedStore.migrateIfNeeded()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        // When the app is put away, refresh the complication and Siri with any new saved dates or theme
        .onChange(of: scenePhase) { phase in
            if phase != .active { refreshComplicationAndSiri() }
        }
    }

    private func refreshComplicationAndSiri() {
        if #available(watchOS 9.0, *) {
            WidgetCenter.shared.reloadAllTimelines()
        }
        if #available(watchOS 10.0, *) {
            WhatDayShortcuts.updateAppShortcutParameters()
        }
    }
}
