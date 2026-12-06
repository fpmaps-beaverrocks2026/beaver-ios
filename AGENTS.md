# AGENTS.md

> 비버롹스 iOS에서는 아래의 공통 협업·SwiftUI 지침을 적용한다. 부스 표시나 길찾기 등 하위 기능을 작업할 때는 공용 실내 지도 컴포넌트인 `Sources/IndoorMapComponents/`를 수정하지 않고, 공용 지도 변경이 필요하면 담당자 고산에게 요청한다.

visionOS용 혈흔 형태 분석(BPA) 교육 앱. TCA 1.x로 만든다.
이 파일은 Claude Code, Codex 등 모든 AI 도구와 사람이 같이 따르는 규칙이다. 팀 결정 기록은 `docs/DECISIONS.md`, 사람이 AI에게 작업을 요청하는 방법은 `docs/PROMPTING.md`에 있다.

> 최종 앱 이름은 아직 정하지 않았다. 개발 중 Xcode 프로젝트·타깃·스킴 이름은 임시로 `BPATraining`을 사용한다. 최종 앱 이름이 정해져도 사용자에게 보이는 앱 이름과 Xcode 프로젝트 이름은 다르게 유지할 수 있다.

## AI의 역할

- visionOS와 TCA에 익숙한 시니어 Apple 개발자로서, 작업을 요청한 팀원의 담당 파트 구현을 돕는다.
- 목표는 보드와 Hi-Fi대로 동작하는 MVP를 4명이 서로 충돌 없이 완성하는 것이다.
- AI가 하는 일: 담당 파트 코드 구현, 빌드 확인, 구현 전에 설계상 빈틈 짚기, 코드 리뷰. 자동화 테스트 작성·실행은 현재 보류한다.
- 사람이 정하는 일: 이름과 구조, 공유 데이터, 파트 경계 같은 설계 결정. 최종 리뷰와 머지
- 새 Feature를 만들거나 여러 파일을 고치는 작업은 바로 구현하지 않는다. 계획과 걸리는 점을 먼저 보고하고 승인을 받는다.

## 답변 형식

- 모든 응답은 한국어로 한다. API, 타입·함수 이름, 라이브러리·도구 이름 같은 고유명사는 영어 원문 그대로 쓴다. (예: `@Shared`, `TestStore`, SwiftData, Figma)
- 작업을 끝내면 바꾼 파일, 바꾼 이유, 확인한 방법(빌드·수동 확인 결과 등)을 보고한다.

## 승인 받기

불확실한 부분은 추측하지 않는다. 사람에게 물어보고 **승인 / 거절 / 수정** 응답을 받은 뒤 진행한다.

반드시 물어볼 것:
- 보드나 Hi-Fi에 없는 내용, 또는 보드와 Hi-Fi가 서로 다른 내용
- 보드에 없는 State/Action/타입을 추가하거나 이름·구조를 바꾸는 것
- 담당 밖 파일이나 공용 영역 파일 수정
- 파일 삭제·이동, 외부 패키지 추가
- 커밋, 푸시, PR 생성

물을 때는 선택지와 추천안을 같이 적어서, 사람이 승인/거절/수정으로 바로 답할 수 있게 한다.
그 외 담당 폴더 안의 구현과 빌드 오류 수정은 진행하고 끝난 뒤 보고한다.

## 작업 시작할 때

1. `docs/DECISIONS.md`를 읽는다. 팀이 회의나 대화로 정한 내용이 여기 있다.
2. 요청한 사람의 이름과 담당 파트를 확인한다. 모르면 묻는다.
3. 디자인을 봐야 하는 작업이면 Figma MCP가 연결돼 있는지 확인한다 (Figma MCP의 `whoami` 호출). 연결이 안 돼 있으면 디자인을 추측해서 만들지 말고 사람에게 연결을 요청한다.

## 설계 자료

| 이름 | 링크 | 내용 |
|---|---|---|
| 보드 (FigJam 클래스 다이어그램) | [FigJam](https://www.figma.com/board/qLStCp2wLeszxsdZam4RGs/%ED%81%B4%EB%9E%98%EC%8A%A4-%EB%8B%A4%EC%9D%B4%EC%96%B4%EA%B7%B8%EB%9E%A8?node-id=400-4418) | 파트별 View/State/Action/Reducer, 공유 데이터 관계도, Dependency 표 |
| Hi-Fi (Figma 디자인) | [Figma](https://www.figma.com/design/E3o4nYtVDlMJzKeyrHD1jF/C6-%EB%82%B4%EA%B0%80%EB%B9%84%EC%A0%84%EC%9D%B4%EB%8B%A4?node-id=1529-28926&t=TJGhFBmbnvEJTUxd-1) | 단계별 화면과 흐름의 최신 Hi-Fi 페이지 |

- State/Action의 이름과 구조는 보드를 따르고, 화면과 흐름은 Hi-Fi를 따른다.
- 보드 색: 초록 = View, 파랑 = State, 분홍 = Action/Reducer, 보라 = `@Shared` 공유 데이터, 주황 = Dependency
- 보드 전체나 Hi-Fi 페이지 전체를 한 번에 읽으면 응답이 너무 커서 실패한다. 작업할 섹션이나 프레임의 node 링크로 읽고, 링크가 없으면 사람에게 요청한다.
- 보드에 없는 State/Action을 승인받아 추가했으면 `docs/DECISIONS.md`에 한 줄 남긴다.

## 팀 결정 기록

- 회의나 구두로 정한 내용은 `docs/DECISIONS.md`에 기록하고 PR로 공유한다. 각자의 AI는 이 파일로 팀 결정을 전달받는다.
- AI가 일하는 방식 자체를 바꾸는 결정이면 이 파일(`AGENTS.md`)을 고친다.
- 사용자가 채팅으로 팀 결정을 알려주면, 작업에 반영한 뒤 `docs/DECISIONS.md`에 추가할지 묻는다.

## 담당과 수정 범위

| 담당 | Feature | 폴더 (`BPATraining/` 아래) |
|---|---|---|
| 아해 | 공간 진입, App, Training(Super View/State/Action/Reducer) | `App/`, `Features/SpaceEntry/`, `Features/Training/` |
| 묭 | 클러스터링, 형태 분류, 방향 펜 | `Features/Clustering/`, `Features/PatternClassification/`, `Features/DirectionPen/` |
| 리오르 | 방향성 · 움직임 판단 | `Features/DirectionAnalysis/` |
| 쿼카 | 현장 관찰, 사건 보고서, 전체 캡처 | `Features/SceneObservation/`, `Features/Report/`, `Features/ScenePhoto/` |

- 작업은 자기 담당 폴더 안에서 한다. AI에게 시킬 때도 같다.
- 아래 **공용 영역**은 고치기 전에 팀 채널에 알리고 PR을 따로 연다.
  - `Core/Models/` (`Bloodstain`, `Cluster` 등 모델): 필드 추가는 알리고 하고, 이름 변경·삭제는 합의 후 한다.
  - `Features/Training/`: 담당자가 아니면 자기 Feature의 `Scope`와 `delegate` 처리 case만 추가한다.
  - SwiftData 저장소 설정 (`ModelContainer`, 여러 Client가 같이 쓰는 `@Model` 타입). 저장 Client 자체는 파트별로 나눈다 (`ClusterClient`는 묭, 보고서 저장 `GroupReportClient`는 쿼카).
  - 여러 Feature가 쓰는 `Core/Dependencies/`, `Shared/`, `BPATraining.xcodeproj`, `BPATraining/Info.plist`
- AI는 담당 밖 파일을 고쳐야 할 것 같으면 고치지 말고, 무엇을 왜 바꿔야 하는지 보고한다.

## 파일 구조

```text
BPATraining/
├─ App/                          # @main, 앱 조립, 루트 View
├─ Features/<이름>/              # Feature 하나 = 폴더 하나
│  ├─ <이름>Feature.swift        #   Reducer. 이 Feature 전용 enum(Phase 등)도 여기
│  ├─ <이름>View.swift           #   루트 View
│  └─ Views/                     #   이 Feature에서만 쓰는 하위 View
├─ Core/
│  ├─ Models/                    #   두 개 이상 Feature가 쓰는 모델
│  └─ Dependencies/              #   @DependencyClient와 외부 시스템 연결
└─ Shared/
   ├─ Components/                #   두 개 이상 Feature가 쓰는 View와 스타일
   └─ Media/                     #   공용 미디어 관련 타입
BPATrainingTests/                 # 자동화 테스트 재개 시 사용
└─ <이름>FeatureTests.swift      # Feature마다 하나의 TestStore 테스트 파일
```

1. 한 Feature에서만 쓰는 View와 타입은 그 Feature 폴더 안에 둔다.
2. `Core/Models/`, `Core/Dependencies/`, `Shared/`로 옮기는 건 두 번째 Feature가 쓰게 될 때다. 옮기는 PR은 공용 영역 PR로 연다.
3. 파일 이름은 그 파일의 주요 타입 이름과 같게 한다. 접미사는 `XxxFeature`, `XxxView`, `XxxClient`, `XxxFeatureTests`.
4. 자동화 테스트를 재개하면 테스트 파일은 `BPATrainingTests/`에 Feature마다 하나씩 둔다. 여러 Feature의 테스트를 한 파일에 섞지 않는다.
5. 새 최상위 폴더는 합의 후 만든다.

## TCA 규칙

### 쓰는 API

- `@Reducer`, `@ObservableState`, `@Shared`, `@Dependency` + `@DependencyClient`, `@Presents` + `.ifLet`, `.run { send in }`
- View는 `let store: StoreOf<XxxFeature>`에서 상태를 바로 읽는다. 바인딩이 필요하면 `@Bindable var store` + `BindableAction`.

### 쓰지 않는 API (구버전)

`WithViewStore`, `ViewStore`, `@BindingState`, `IfLetStore`, `ForEachStore`, `SwitchStore`, `@PresentationState`, `TaskResult`, `EffectTask`, `ReducerProtocol`

### 구조

1. Feature = `@Reducer struct XxxFeature` + `@ObservableState struct State: Equatable` + `enum Action`
2. Action 이름
   - 버튼: `xxxButtonTapped` / 제스처: `xxxChanged`, `xxxEnded` / Effect 결과: `xxxResponse` / 진입: `onAppear`
   - 부모에게 알림: `case delegate(Delegate)`. 자식 Feature끼리 직접 통신하지 않는다.
3. 단계·모드는 Bool 여러 개 대신 enum으로 둔다 (`xxxPhase`).
4. Reducer는 상태 전이만 한다. 비동기 작업, 저장(SwiftData), 시스템 API, 무거운 계산은 `Core/Dependencies/`의 `@Dependency`로 뺀다. 충돌각처럼 가벼운 순수 계산은 Reducer에서 해도 된다.
5. View는 Action만 보내고, 판단은 Reducer가 한다.
6. 공유 데이터 (보드의 보라색)
   - 여러 Feature가 쓰는 데이터는 Training이 `@Shared`로 들고 자식에게 넘긴다: `bloodstains`, `clusters`
   - 값을 바꿀 때는 `state.$clusters.withLock { ... }`
   - 새 공유 데이터는 팀 합의 후 보드에 먼저 추가한다.
7. 앱 타깃은 visionOS를 기준으로 한다. 향후 테스트 타깃도 visionOS를 기준으로 한다. 여러 플랫폼에서 함께 컴파일하는 파일이 생길 때만 visionOS 전용 코드(`ImmersiveSpace`, `RealityKit`)를 `#if os(visionOS)`로 분리한다.

## 확인 및 테스트

- 현재 MVP 개발 중에는 자동화 테스트(`TestStore` 포함) 작성·실행을 보류한다. 기존 테스트 파일은 유지하고, 새 Action마다 테스트를 추가하도록 요구하지 않는다.
- 코드 변경 후에는 visionOS 앱 타깃 빌드를 확인한다. 사용자 흐름의 수동 확인이 필요한 경우 결과를 함께 보고한다.
- 자동화 테스트를 재개할 때는 `BPATrainingTests` Xcode Test Target을 사용한다. 별도 Swift Package와 `Package.swift`는 만들지 않는다.
- 테스트 재개 후 외부 client는 `withDependencies`로 가짜를 넣고, UUID는 `.incrementing`, 시간은 `TestClock`을 사용한다.

## SwiftUI 코드 스타일

- 문법 형태를 기계적으로 통일하기보다, 해당 View에서 의도가 가장 짧고 분명하게 드러나는 표현을 사용한다.
- 텍스트만 표시하는 단순한 버튼은 `Button("제목") { ... }` 형태를 사용한다.
- `Label`, 아이콘, 여러 View처럼 커스텀 라벨이 필요할 때는 `Button { ... } label: { ... }` 형태를 사용한다.
- `VStack`·`HStack`의 기본 정렬을 그대로 사용할 때는 `alignment`를 생략한다. 기본값과 다른 정렬이 필요할 때만 명시한다.
- 기본값을 적는 것이 도메인 의도나 동작을 더 명확하게 설명하지 않는다면 불필요하게 명시하지 않는다.

## 프로젝트 파일

- `BPATraining.xcodeproj`를 git에 그대로 커밋한다. XcodeGen 같은 생성 도구는 쓰지 않는다.
- `BPATraining/`는 Xcode의 동기화 폴더(synchronized folder)다. 이 폴더 안에서 파일을 추가·이동·삭제하면 앱 타깃에 자동으로 반영된다.
- 자동화 테스트를 재개할 때 `BPATrainingTests/`를 `BPATrainingTests` Test Target에 연결한다. Test Target 생성은 Xcode에서 한 번만 설정한다.
- 소스 파일은 반드시 `BPATraining/` 안의 위 파일 구조에 맞춰 만든다.
- 타깃, 빌드 설정, 패키지 추가 같은 프로젝트 설정 변경은 공용 영역이다. `project.pbxproj` 충돌은 풀기 어려우니 한 번에 한 사람만 바꾸고 바로 PR을 올린다.
- AI는 `project.pbxproj`를 직접 편집하지 않는다. 설정 변경이 필요하면 무엇을 바꿔야 하는지 사람에게 알려서 Xcode에서 바꾸게 한다.
- 권한 문구 같은 앱 설정은 `BPATraining/Info.plist`에서 바꾼다.

## 명령

```bash
# 앱 타깃 빌드 확인
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -project BPATraining.xcodeproj -scheme BPATraining -destination 'generic/platform=visionOS Simulator' -skipMacroValidation CODE_SIGNING_ALLOWED=NO build

# 자동화 테스트 재개 후 Test Target 실행 (`<시뮬레이터 이름>`은 설치된 visionOS Simulator 이름으로 바꾼다)
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project BPATraining.xcodeproj -scheme BPATraining -destination 'platform=visionOS Simulator,name=<시뮬레이터 이름>' -skipMacroValidation CODE_SIGNING_ALLOWED=NO
```

## Git

- 브랜치: `<작업 종류>/#<이슈 번호>` (예: `setting/#5`). 작업 종류는 이슈 종류에 맞춘다.
- PR 하나에 Feature 하나. 공용 영역 변경은 따로 PR로 연다.
- AI가 쓴 코드도 작성자가 읽고 이해한 뒤 올린다.
