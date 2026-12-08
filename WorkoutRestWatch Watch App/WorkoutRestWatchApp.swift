//
//  WorkoutRestWatchApp.swift
//  WorkoutRestWatch Watch App
//
//  Created by 김선웅 on 12/8/26.
//

import ComposableArchitecture
// 코드에서 직접 쓰지는 않지만, Data를 링크해야 WorkoutSessionClient의 실제 구현(liveValue)이 쓰인다.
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
