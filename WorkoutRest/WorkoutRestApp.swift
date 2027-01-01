//
//  WorkoutRestApp.swift
//  WorkoutRest
//
//  Created by 김선웅 on 11/11/26.
//

import AppIntents
import ComposableArchitecture
import Data
import Domain
import RestTimerFeatureImpl
import OSLog
import SwiftUI
import UserNotifications

final class RestNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    private nonisolated static let log = Logger(subsystem: "com.woong.WorkoutRest", category: "RestNotification")

    nonisolated static func presentation(for identifier: String) -> UNNotificationPresentationOptions {
        identifier == RestNotificationClient.identifier ? [.banner, .list, .sound] : []
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        let options = Self.presentation(for: notification.request.identifier)
        if !options.isEmpty {
            let token = notification.request.content.userInfo["event"] as? String ?? "-"
            Self.log.notice("포그라운드 수신 id=\(token, privacy: .public) 배너·목록·소리 요청")
        }
        return options
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let request = response.notification.request
        guard request.identifier == RestNotificationClient.identifier else { return }
        let token = request.content.userInfo["event"] as? String ?? "-"
        Self.log.notice("사용자가 알림에 응답 id=\(token, privacy: .public)")
    }

    nonisolated static func checkDelivered() async {
        let notifications = await UNUserNotificationCenter.current().deliveredNotifications()
        for notification in notifications where notification.request.identifier == RestNotificationClient.identifier {
            let token = notification.request.content.userInfo["event"] as? String ?? "-"
            log.notice("앱 활성화 시 알림센터에 남아 있음 id=\(token, privacy: .public) 전달 시각=\(notification.date.timeIntervalSince1970)")
        }
    }
}

@main
struct WorkoutRestApp: App {
    private static let notificationDelegate = RestNotificationDelegate()
    @Environment(\.scenePhase) private var scenePhase
    private let activities = WorkoutActivityController()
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
        let handler = NextSetHandler { [store, activities] id in
            store.send(.task)
            let journal = store.journal
            let state = WorkoutActivityAttributes.ContentState(
                restStart: journal.restingSince, seconds: journal.fixedSeconds
            )
            // 이전 휴식의 잠금화면 버튼이 새 휴식을 종료하지 않도록 한다.
            guard state.canSkip(id: id, now: .now) else { return }
            await store.send(.timer(.skipRest)).finish()
            await activities.sync(store.journal).value
        }
        AppDependencyManager.shared.add(dependency: handler)
        let setType = SetTypeHandler { [store, activities] id, number, typeID in
            store.send(.task)
            guard let start = store.journal.workoutStartedAt ?? store.journal.restingSince,
                  NextSetIntent.identifier(for: start) == id,
                  let type = WorkoutSetType(rawValue: typeID),
                  type == store.journal.currentSetType.next else { return }
            await store.send(.selectSetType(type, setNumber: number)).finish()
            await activities.sync(store.journal).value
        }
        AppDependencyManager.shared.add(dependency: setType)
        let presets = RestPresetHandler { [store, activities] id, seconds in
            store.send(.task)
            let journal = store.journal
            guard let start = journal.workoutStartedAt ?? journal.restingSince,
                  NextSetIntent.identifier(for: start) == id,
                  store.timer.presets.contains(.seconds(seconds)) else { return }
            await store.send(.timer(.lockScreenPreset(.seconds(seconds)))).finish()
            if store.timer.isResting { store.send(.timer(.resume)) }
            await activities.sync(store.journal).value
        }
        AppDependencyManager.shared.add(dependency: presets)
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
                .task(id: scenePhase) {
                    if scenePhase == .active { await RestNotificationDelegate.checkDelivered() }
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
