// swift-tools-version: 6.2
import PackageDescription

// 모듈 의존 방향은 AGENTS.md의 "프로젝트 규칙"을 따른다.
//
//  App ─────────────▶ Feature Impl, Data, Domain, TCA
//  Feature Impl ────▶ 자기 Interface, 다른 Feature의 Interface, Domain, Core, TCA
//  Feature Interface ▶ Domain
//  Data ────────────▶ Domain, Core, swift-dependencies
//  Domain ──────────▶ swift-dependencies (UI·저장소 프레임워크 import 금지)
//  Core ────────────▶ 없음

let composableArchitecture: Target.Dependency = .product(
    name: "ComposableArchitecture",
    package: "swift-composable-architecture"
)
let dependencies: Target.Dependency = .product(name: "Dependencies", package: "swift-dependencies")
let dependenciesMacros: Target.Dependency = .product(name: "DependenciesMacros", package: "swift-dependencies")

// MARK: - Feature

/// Feature 하나를 Interface·Impl·Tests 타깃 세 개로 만든다.
/// Interface/Impl 분리는 Feature에만 하므로, Feature는 항상 이 헬퍼로 추가한다.
struct Feature {
    let name: String
    /// 의존할 다른 Feature 이름. 그 Feature의 Interface에만 연결된다 (Impl끼리 의존 금지).
    var dependsOn: [String] = []

    var interface: String { "\(name)FeatureInterface" }
    var impl: String { "\(name)FeatureImpl" }

    var targets: [Target] {
        [
            .target(
                name: interface,
                dependencies: ["Domain"],
                path: "Sources/Feature/\(name)/Interface"
            ),
            .target(
                name: impl,
                dependencies: [
                    .target(name: interface),
                    "Domain",
                    "Core",
                    composableArchitecture,
                ] + dependsOn.map { Target.Dependency.target(name: "\($0)FeatureInterface") },
                path: "Sources/Feature/\(name)/Impl"
            ),
            .testTarget(
                name: "\(impl)Tests",
                dependencies: [.target(name: impl), composableArchitecture],
                path: "Tests/Feature/\(name)"
            ),
        ]
    }

    var product: Product {
        .library(name: impl, targets: [impl])
    }
}

let features: [Feature] = [
    Feature(name: "RestTimer"),
    Feature(name: "WatchSession"),
]

// MARK: - Package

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
    ] + features.map(\.product),
    dependencies: [
        .package(url: "https://github.com/pointfreeco/swift-composable-architecture", from: "1.26.0"),
        .package(url: "https://github.com/pointfreeco/swift-dependencies", from: "1.17.0"),
    ],
    targets: [
        .target(
            name: "Core",
            path: "Sources/Core"
        ),
        .target(
            name: "Domain",
            dependencies: [dependencies, dependenciesMacros],
            path: "Sources/Domain"
        ),
        .testTarget(
            name: "DomainTests",
            dependencies: ["Domain"],
            path: "Tests/Domain"
        ),
        .target(
            name: "Data",
            dependencies: ["Domain", "Core", dependencies],
            path: "Sources/Data"
        ),
        .testTarget(
            name: "DataTests",
            dependencies: ["Data"],
            path: "Tests/Data"
        ),
    ] + features.flatMap(\.targets)
)
