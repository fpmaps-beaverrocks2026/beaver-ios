# 부스 평론 Firebase 연결

## 로컬 에뮬레이터

레포 루트에서 Auth와 Firestore 에뮬레이터를 실행한다.

```sh
firebase emulators:start --only auth,firestore --project demo-beaverrocks-reviews --config Firebase/firebase.json
```

Xcode의 `BEAVERROCKS` 스킴에서 Run 인자 `-ReviewFirebaseEmulator`를 추가하고 Debug 시뮬레이터로 실행한다. 이 인자를 사용하면 Auth는 `127.0.0.1:9099`, Firestore는 `127.0.0.1:8080`에 접속한다.
다른 포트에서 에뮬레이터를 실행할 때는 같은 스킴에 `REVIEW_FIREBASE_AUTH_PORT`와 `REVIEW_FIRESTORE_PORT` 환경 변수를 설정한다.

`ReviewFirebaseIntegrationTests`를 실행하려면 Test 동작에 `-ReviewFirebaseEmulator`와 `-ReviewFirebaseResetEmulatorAuth`를 전달한다. 두 번째 인자는 Keychain의 에뮬레이터 인증 세션을 초기화한다. 비어 있는 에뮬레이터를 다시 시작했을 때는 Run 동작에도 이 인자를 한 번 사용한다. Firebase Auth는 Keychain을 사용하므로 시뮬레이터 빌드의 기본 서명을 사용한다.

## 팀 프로젝트 연결

1. Firebase 콘솔에서 iOS 번들 ID `org.beaverrocks.BEAVERROCKS`를 등록한다.
2. `GoogleService-Info.plist`를 다운로드해 `BEAVERROCKS/`에 둔다. 파일은 Git에서 제외한다.
3. Cloud Firestore와 Firebase Authentication의 익명 로그인을 활성화한다. 대상 프로젝트에서 기존 Firestore 규칙을 사용 중이면 `boothReviews` 규칙과 인덱스를 합친 뒤 배포한다.

`boothReviews` 문서는 `authorUID_gameNo`를 ID로 사용한다. Firebase UID가 같은 사용자는 한 부스에 평론 하나를 작성하거나 수정할 수 있다. `updatedAt`은 서버 시각이며 목록은 최신순으로 표시한다.

작성 화면의 별점 1~5점은 `score`에 20~100점으로 저장한다. 기존 문서도 같은 `score` 필드로 읽는다. `authorName`은 선택 닉네임이며, 값이 없으면 익명으로 표시한다. 팀 Firebase에서 새 앱으로 등록하려면 업데이트된 Firestore 규칙이 필요하다.

`monitorConsent`는 행사 당일 비버롹스 앱 부스의 대형 모니터에 닉네임과 평론을 실시간으로 표시하는 데 대한 동의다. 앱의 평론 목록은 동의 여부와 관계없이 평론을 보여준다. 행사 모니터는 여러 부스의 평론 중 `monitorConsent == true`인 문서만 구독해 표시한다. 값이 `false`거나 없는 평론은 모니터 목록에서 제외한다.

## 서버 저장 확인

Firestore가 등록 트랜잭션의 완료를 응답하면 앱이 평론 완료 화면을 연다. 완료 화면의 정보 아이콘에서 프로젝트 ID와 `boothReviews/<문서 ID>`를 확인할 수 있다. 같은 Firebase 프로젝트의 Firestore 데이터 탭에서 해당 문서의 `updatedAt`과 평론 내용을 대조한다. `demo-beaverrocks-reviews`는 로컬 에뮬레이터 프로젝트다.
