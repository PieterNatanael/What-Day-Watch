//
//  What_Day__WatchApp.swift
//  What Day? Watch Watch App
//
//  Created by Pieter Yoshua Natanael on 14/05/24.
//

import SwiftUI
#if canImport(WidgetKit)
import WidgetKit
#endif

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
        // When the app is put away, refresh the complication with any new saved dates or theme
        .onChange(of: scenePhase) { phase in
            if phase != .active { reloadComplications() }
        }
    }

    private func reloadComplications() {
        #if canImport(WidgetKit)
        if #available(watchOS 9.0, *) {
            WidgetCenter.shared.reloadAllTimelines()
        }
        #endif
    }
}
