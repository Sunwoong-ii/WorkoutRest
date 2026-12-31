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
import UserNotifications

private final class RestNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        notification.request.identifier == "rest-end" ? [.sound] : []
    }
}

@main
struct WorkoutRestApp: App {
    private static let notificationDelegate = RestNotificationDelegate()
    @Environment(\.scenePhase) private var scenePhase
    @State private var activities = WorkoutActivityController()
    private let store = Store(initialState: WorkoutFeature.State()) {
        WorkoutFeature()
    } withDependencies: {
        #if DEBUG && targetEnvironment(simulator)
        // 시뮬레이터에는 실제 Watch가 없어서, 연결 상태 화면을 시뮬레이션 심박수로 확인한다.
        if WorkoutOptions.watchEnabled { $0.watchHeartRate = .simulated }
        #endif
    }

    init() {
        UNUserNotificationCenter.current().delegate = Self.notificationDelegate
        // Watch가 운동 세션 미러링을 시작하면 이 앱이 화면 없이 백그라운드로 실행될 수 있다.
        // 화면이 뜨기 전에도 미러링 시작 핸들러가 있어야 해서 시작할 때 실제 구현을 만들어 둔다.
        if WorkoutOptions.watchEnabled { _ = WatchHeartRateClient.liveValue }
    }

    var body: some Scene {
        WindowGroup {
            WorkoutView(store: store)
                .onChange(of: store.journal) { _, journal in
                    activities.sync(journal)
                }
                .onChange(of: scenePhase, initial: true) { _, phase in
                    if phase == .active {
                        store.send(.task)
                        activities.sync(store.journal)
                    }
                }
        }
    }
}
