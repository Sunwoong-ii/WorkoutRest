// swift-tools-version: 6.2
import PackageDescription

// 모듈 의존 방향은 AGENTS.md의 "프로젝트 규칙"을 따른다.
//
//  App ─────────────▶ Feature Impl, Data, Domain
//  Feature Impl ────▶ 자기 Interface, 다른 Feature의 Interface, Domain, Core, TCA
//  Feature Interface ▶ Domain
//  Data ────────────▶ Domain, Core
//  Domain ──────────▶ UI·저장소 프레임워크 import 금지
//  Core ────────────▶ 없음

let package = Package(
    name: "WorkoutRestModules",
    platforms: [
        .iOS(.v26),
        .watchOS(.v26),
    ],
    products: [
        .library(name: "Core", targets: ["Core"]),
        .library(name: "Domain", targets: ["Domain"]),
        .library(name: "Data", targets: ["Data"]),
    ],
    targets: [
        .target(
            name: "Core",
            path: "Sources/Core"
        ),
        .target(
            name: "Domain",
            path: "Sources/Domain"
        ),
        .target(
            name: "Data",
            dependencies: ["Domain", "Core"],
            path: "Sources/Data"
        ),
    ]
)
