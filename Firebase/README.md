# 부스 평론 Firebase 연결

## 로컬 에뮬레이터

레포 루트에서 Auth와 Firestore 에뮬레이터를 실행한다.

```sh
firebase emulators:start --only auth,firestore --project demo-beaverrocks-reviews --config Firebase/firebase.json
```

Xcode의 `BEAVERROCKS` 스킴에서 Run 인자 `-ReviewFirebaseEmulator`를 추가하고 Debug 시뮬레이터로 실행한다. 이 인자를 사용하면 Auth는 `127.0.0.1:9099`, Firestore는 `127.0.0.1:8080`에 접속한다.
다른 포트에서 에뮬레이터를 실행할 때는 같은 스킴의 Run 또는 Test 동작에 `REVIEW_FIREBASE_AUTH_PORT`와 `REVIEW_FIRESTORE_PORT`를 설정한다. 별도 에뮬레이터 프로젝트를 쓰는 경우 `REVIEW_FIREBASE_PROJECT_ID`에 같은 프로젝트 ID를 지정한다.

`ReviewFirebaseIntegrationTests`를 실행하려면 Test 동작에 `-ReviewFirebaseEmulator`와 `-ReviewFirebaseResetEmulatorAuth`를 전달한다. 두 번째 인자는 Keychain의 에뮬레이터 인증 세션을 초기화한다. 비어 있는 에뮬레이터를 다시 시작했을 때는 Run 동작에도 이 인자를 한 번 사용한다. Firebase Auth는 Keychain을 사용하므로 시뮬레이터 빌드의 기본 서명을 사용한다.

## 팀 프로젝트 연결

1. Firebase 콘솔에서 iOS 번들 ID `org.beaverrocks.BEAVERROCKS`를 등록한다.
2. `GoogleService-Info.plist`를 다운로드해 `BEAVERROCKS/`에 둔다. 파일은 Git에서 제외한다.
3. Cloud Firestore와 Firebase Authentication의 익명 로그인을 활성화한다. 대상 프로젝트의 Firestore 규칙과 인덱스를 확인한다. 다른 기능이 함께 쓰는 프로젝트라면 배포 전에 해당 규칙과 평론 규칙을 병합한다. 앱은 작성자의 문서에 직접 쓰고, 행사 모니터는 공개 동의 문서를 읽는다.

`boothReviews` 문서는 `authorUID_gameNo`를 ID로 사용한다. Firebase UID가 같은 사용자는 한 부스에 평론 하나를 작성하거나 수정할 수 있다. `updatedAt`은 서버 시각이며 목록은 최신순으로 표시한다.

작성 화면의 별점 1~5점은 `score`에 20~100점으로 저장한다. 기존 문서도 같은 `score` 필드로 읽는다. `authorName`은 선택 닉네임이며, 값이 없으면 익명으로 표시한다. 팀 Firebase에서 새 앱으로 등록하려면 업데이트된 Firestore 규칙이 필요하다.

`monitorConsent`는 행사 당일 비버롹스 앱 부스의 대형 모니터에 닉네임과 평론을 실시간으로 표시하는 데 대한 동의다. 앱의 평론 목록은 동의 여부와 관계없이 평론을 보여준다. 행사 모니터는 여러 부스의 평론 중 `monitorConsent == true`인 문서만 구독해 표시한다. 값이 `false`거나 없는 평론은 모니터 목록에서 제외한다.

## 서버 저장 확인

앱이 Firestore 트랜잭션으로 `boothReviews`에 직접 저장하고, 서버가 커밋을 확인하면 평론 완료 화면을 연다. Cloud Functions를 쓰지 않으므로 무료 Spark 요금제에서 동작한다. 완료 화면의 정보 아이콘에서 프로젝트 ID와 `boothReviews/<문서 ID>`를 확인할 수 있다. 같은 Firebase 프로젝트의 Firestore 데이터 탭에서 해당 문서의 `updatedAt`과 평론 내용을 대조한다. `demo-beaverrocks-reviews`는 로컬 에뮬레이터 프로젝트다.

## 게시 검증, 신고 및 삭제

`boothReviews`는 앱과 행사 모니터가 읽는 공개 컬렉션이다. 앱의 `ReviewContentFilter`는 닉네임과 본문의 비속어를 `***`로 치환한 뒤 저장한다. 전화번호와 이메일 주소가 있으면 지워 달라는 안내를 표시한다. Firestore 규칙은 작성자 UID, 문서 형식, 운영 보류·차단 여부를 확인한다. 내용 검사는 앱에서 실행된다. 이미 저장된 평론도 앱에서 표시할 때 본문과 닉네임의 비속어를 `***`로 바꿔 보여 준다. 운영팀은 신고를 확인하고 필요한 게시 조치를 처리한다. 운영자가 숨기거나 사용자가 평론 또는 계정을 삭제하면 공개 문서를 제거하므로, 행사 모니터는 기존의 동의 조건(`monitorConsent == true`)으로 구독할 수 있다.

- 평론의 `⋯` 메뉴에서 신고하면 메일 앱이 열리고, 신고 사유·부스 번호·평론 ID가 채워진 메일을 `hello@plusminus-zero.com`으로 보낸다. 작성자 차단은 해당 기기에 저장되며 두 평론 목록에 적용된다.
- `평론` 목록의 내 글 카드와 `부스 상세 → 내 평론` 카드의 쓰레기통 버튼에서 해당 평론을 삭제할 수 있다. 앱이 `작성자UID_부스번호` 문서를 직접 삭제한다. 규칙은 본인 UID로 시작하는 문서만 삭제를 허용한다.
- `나의 기록 → 평론 설정`에서 차단을 해제하거나 익명 계정 및 평론 삭제를 시작할 수 있다. 앱이 작성자 UID의 공개 평론을 모두 삭제한 뒤 익명 Auth 계정을 지운다. 앱은 성공을 확인한 뒤 기기의 평론과 차단 목록을 정리한다.
- 신고 담당자는 운영 시간에 접수된 신고를 확인하고, 조치 결과와 필요한 문의를 처리한다. 운영 도구의 조회 결과에는 평론 본문이 포함되므로 팀의 운영 계정으로만 실행한다.

### 신고 처리

Firebase 운영 권한을 가진 계정의 Application Default Credentials를 사용한다. 운영 프로젝트 ID를 명시하고 `Firebase/functions`에서 실행한다. 처음 실행할 때는 해당 폴더에서 `npm ci`를 실행한다.

```sh
export GOOGLE_CLOUD_PROJECT=<운영-프로젝트-ID>
npm run moderate -- hide <reviewID>
npm run moderate -- release <reviewID>
npm run moderate -- block <authorUID>
```

`hide`는 문제 평론을 공개 목록과 행사 모니터에서 내리고 평론을 운영팀만 볼 수 있는 상태로 보관한다. `release`는 보류를 해제해 작성자가 새 평론을 게시할 수 있게 한다. `block`은 작성자의 게시를 중지하고 공개 평론을 내린다.

### 배포 및 확인

Functions 없이 Firestore 규칙만 배포한다. 레포 루트(`BEAVERROCKS/`)에서 실행한다.

```sh
firebase deploy --only firestore:rules --project beaver-rocks --config Firebase/firebase.json
```

`npm run moderate -- hide|block|release`는 Firestore만 사용하므로 계속 쓸 수 있다. `hide`로 내린 평론(`boothReviewHolds`)과 `block`한 작성자(`boothReviewAccounts.publishingBlocked`)는 규칙에서 재게시를 막는다. 신고 접수는 메일함에서 확인한다. `Firebase/functions/`의 Node 패키지는 운영 CLI와 이전 서버 구현을 보관한다.
