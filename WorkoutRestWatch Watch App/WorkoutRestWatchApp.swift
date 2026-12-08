//
//  WorkoutRestWatchApp.swift
//  WorkoutRestWatch Watch App
//
//  Created by 김선웅 on 12/8/26.
//

import ComposableArchitecture
import Data
import SwiftUI
import WatchSessionFeatureImpl

@main
struct WorkoutRestWatchApp: App {
    private let store = Store(initialState: WatchSessionFeature.State()) {
        WatchSessionFeature()
    }

    var body: some Scene {
        WindowGroup {
            WatchSessionView(store: store)
        }
    }
}
