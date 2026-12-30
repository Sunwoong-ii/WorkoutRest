# WorkoutRest

<!--
  설치한 뒤 이 프로젝트에 맞게 채우는 영역이다. 하네스를 갱신해도 이 영역은 바뀌지 않는다.
  - 소개: 무엇을 하는 앱인지 한두 문장
  - 구조: 주요 모듈·디렉터리와 역할. 길면 별도 문서로 두고 링크만 남긴다
  - 프로젝트 규칙: 이 프로젝트에만 있는 규칙. 특정 파일에만 해당하면 .claude/rules/project/에 paths를 달아 둔다
-->

운동 세트 사이 휴식 시간을 재는 iOS 앱이다. 정해 둔 시간만큼 쉬는 고정 시간 휴식과, Apple Watch로 잰 심박수가 목표 BPM 아래로 내려오면 끝나는 BPM 휴식을 지원한다. Watch 앱이 운동 세션으로 심박수를 재서 iPhone에 미러링한다.

## 구조

- `WorkoutRest/`: iOS 앱 타깃. 의존성을 조립하고 Root 화면을 띄우는 일만 하고 얇게 유지한다.
- `WorkoutRestWatch Watch App/`: watchOS 앱 타깃(iOS 앱에 포함된다). 측정 화면(`WatchSession`)을 띄우는 일만 한다.
  - Watch 심박수는 HealthKit 운동 세션 미러링으로 iPhone에 보낸다. Watch 쪽 `WorkoutSessionClient`, iPhone 쪽 `WatchHeartRateClient`
  - iPhone 앱을 빌드하면 Watch 앱과 그 패키지도 watchOS용으로 함께 빌드된다
  - `Packages/Sources/Domain/Entity/WorkoutJournal.swift`의 `WorkoutOptions.watchEnabled`로 워치 기능을 켜고 끈다. 기본값은 false다. 켰을 때만 DEBUG 시뮬레이터에서 심박수를 시뮬레이션한다.
- iPhone의 `WorkoutFeature`가 휴식 타이머와 운동 기록을 관리한다. 첫 휴식부터 세트별로 기록하고 운동 종료 시 이력을 저장한다. 시작 시각으로 진행 중인 휴식을 복구한다.
- `Packages/`: 로컬 SPM 패키지 `WorkoutRestModules`. 앱의 모듈은 모두 여기에 둔다.
  - `Core`: 도메인을 모르는 공통 유틸 (Extension, Logger 등)
  - `Domain`: Entity, Repository 계약, 여러 기능이나 iOS·Watch가 함께 쓰는 비즈니스 규칙
  - `Data`: Repository 구현 (SwiftData, HealthKit, WatchConnectivity 등)
  - `Feature/<이름>/Interface`, `Feature/<이름>/Impl`: 화면 기능
- 아키텍처: Clean Architecture + Repository + TCA. DI는 swift-dependencies(`@Dependency`)로 한다.

## 프로젝트 규칙

- 모듈 의존 방향 (Package.swift의 타깃 의존성으로 지킨다)
  - App → Feature Impl, Data, Domain, TCA (Root Reducer와 Store를 만들기 위해)
  - Feature Impl → 자기 Interface, 다른 Feature의 Interface, Domain, Core, TCA
  - Feature Interface → Domain
  - Data → Domain, Core, swift-dependencies
  - Domain → swift-dependencies만 (UI·저장소 프레임워크를 import하지 않는다)
  - Core → 다른 모듈에 의존하지 않는다
- Interface/Impl 분리는 Feature에만 한다. Core·Domain·Data는 나누지 않는다.
- Feature Impl끼리는 서로 의존하지 않는다. 화면 이동은 앱의 Root Reducer가 맡고, Feature는 `.delegate` 액션으로 바깥에 알린다.
- Repository 계약은 Domain에 두고(`TestDependencyKey`), 실제 구현은 Data에 둔다(`DependencyKey`의 `liveValue`). Repository를 그대로 전달만 하는 UseCase는 만들지 않는다.
- 작업은 작은 단계로 나누고, 단계마다 검증한 뒤 커밋한다. 커밋 메시지는 `<type>: 한국어 설명`으로 쓴다 (type: feat, fix, docs, chore, test, refactor).

<!-- harness:begin — 이 아래는 하네스가 관리한다. 고칠 내용은 하네스 저장소의 template/AGENTS.md에 반영한다. -->

## 빌드·테스트

| 할 일 | 명령 |
|---|---|
| 코드를 바꾼 뒤 검증 (앱 빌드 + 바뀐 모듈 테스트) | `scripts/harness/verify` |
| 무엇을 돌릴지 미리 보기 | `scripts/harness/verify --plan` |
| PR 전에 브랜치 전체 변경 검증 | `scripts/harness/verify --base <기본 브랜치>` |
| 빌드만 | `scripts/harness/build` |
| 앱 단위 테스트 / 특정 스킴 테스트 | `scripts/harness/test` / `scripts/harness/test --scheme <스킴>` |
| 앱을 실행해 화면 확인 | `scripts/harness/run` → `scripts/harness/ui tree` · `tap` · `shot` |

- 스킴, 시뮬레이터, 프로젝트 생성 명령은 `.harness/project.json`에 있고 스크립트가 이 파일을 읽는다. `xcodebuild`를 직접 구성하지 않는다.
- 실패하면 출력에 나온 첫 에러의 위치부터 고친다. 전체 로그와 결과 번들은 `.harness/out/`에 있다.
- 화면을 바꿨으면 앱을 실행해 확인한다. 절차는 `ios-ui-check` 스킬(ios-harness 플러그인)에 있고, 다른 에이전트는 `scripts/harness/ui --help`를 본다.
- 결과는 실제로 실행한 명령과 출력으로 보고한다. 실행하지 못한 검증은 못 했다고 밝힌다.
- PR 전 또는 리뷰 요청 시 Claude Code는 `ios-harness:ios-reviewer`, Codex는 `ios-reviewer`에 검토를 맡긴다. 위임할 수 없으면 `scripts/harness/ios-reviewer.md`를 읽고 같은 기준으로 직접 검토한 뒤 직접 검토했다고 밝힌다. PR 전에 차단 항목을 고친다.

## 에이전트 공통 권한

- 서명 파일(`*.p12`, `*.p8`, `*.mobileprovision`)과 `.env`, `.env.*`는 읽거나 수정하지 않는다. 생성 파일과 `*.pbxproj`는 직접 고치지 않는다.
- 자동 훅이 없거나 꺼져 있으면 파일을 읽거나 고치기 전에 `scripts/harness/guard read <경로>` 또는 `scripts/harness/guard edit <경로>`로 검사한다. 거부된 파일은 열거나 변경하지 않는다.
- 외부에 반영하거나 변경을 잃을 수 있는 Git·GitHub 명령은 `scripts/harness/guard command git …` 또는 `scripts/harness/guard command gh …`로 검사한다. 명령은 실행되지 않는다. 종료 코드 2는 거부, 3은 사용자 요청이나 승인이 필요함을 뜻한다. 허용돼도 아래 규칙을 지킨다.

## 꼭 지킬 규칙

위의 프로젝트 규칙이 아래와 다르면 프로젝트 규칙을 따른다.

- 기존 아키텍처와 패턴을 우선 존중한다. 요청받지 않은 대규모 refactor는 하지 않고, 변경 범위를 작게 유지한다.
- 검증을 통과시키려고 설정을 완화하거나 테스트를 약화하지 않는다.
- 커밋, push, PR 생성·머지는 사용자가 요청하거나 승인한 뒤에 한다. 커밋 전에는 메시지와 대상 파일을 먼저 보여준다.
- 사용자가 명시적으로 요청하지 않으면 파괴적인 git 명령을 쓰지 않는다: `push --force`, `reset --hard`, `clean -fd`, `checkout -- .` / `restore .`, `branch -D`, 이미 push된 브랜치의 rebase.
- `--no-verify` 등으로 훅을 우회하지 않는다. 훅이 막으면 원인을 해결한다.
- 파일을 지정해 스테이징한다. 비밀 정보(API 키, 인증서, 프로비저닝 프로파일, `.env`)와 생성 산출물은 커밋하지 않는다.
- 커밋 메시지와 브랜치 이름은 프로젝트의 기존 관례를 따른다. 모르면 `git log`로 확인한다.
- 충돌을 해결할 때 상대 쪽 변경을 임의로 버리지 않는다. 의도가 불분명하면 확인한다.

## 상황별 규칙

Claude Code는 아래 규칙을 해당 파일을 읽을 때 자동으로 불러온다. 다른 에이전트는 작업 전에 해당하는 규칙 파일을 읽는다.

| 다루는 파일 | 규칙 |
|---|---|
| Swift 코드 | `.claude/rules/harness/swift.md`, `swiftui.md`, `concurrency.md`, `dependencies.md` |
| 테스트 코드, 테스트 플랜 | `.claude/rules/harness/testing.md` |
| 프로젝트 파일·빌드 설정(pbxproj, xcproj, xcconfig, entitlements, Info.plist, manifest) | `.claude/rules/harness/project-settings.md` |
| Tuist manifest(`Project.swift`, `Workspace.swift`, `Tuist/`) | `.claude/rules/harness/tuist.md` |
| 이 프로젝트에만 있는 규칙 | `.claude/rules/project/` |

<!-- harness:end -->
