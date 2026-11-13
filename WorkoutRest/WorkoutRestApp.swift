//
//  WorkoutRestApp.swift
//  WorkoutRest
//
//  Created by 김선웅 on 11/11/26.
//

import ComposableArchitecture
import Data
import Domain
import RestTimerFeatureImpl
import SwiftUI

@main
struct WorkoutRestApp: App {
    private let store = Store(initialState: RestTimerFeature.State()) {
        RestTimerFeature()
    } withDependencies: {
        #if DEBUG
        // Watch 앱이 생기기 전까지 Watch 연결 상태 화면을 확인할 수 있게 시뮬레이션 심박수를 쓴다.
        $0.watchHeartRate = .simulated
        #endif
    }

    var body: some Scene {
        WindowGroup {
            RestTimerView(store: store)
        }
    }
}
