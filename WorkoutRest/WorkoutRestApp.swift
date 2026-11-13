//
//  WorkoutRestApp.swift
//  WorkoutRest
//
//  Created by 김선웅 on 11/11/26.
//

import ComposableArchitecture
import RestTimerFeatureImpl
import SwiftUI

@main
struct WorkoutRestApp: App {
    private let store = Store(initialState: RestTimerFeature.State()) {
        RestTimerFeature()
    }

    var body: some Scene {
        WindowGroup {
            RestTimerView(store: store)
        }
    }
}
