# 부스 평론 Firebase 연결

## 로컬 에뮬레이터

레포 루트에서 Auth와 Firestore 에뮬레이터를 실행한다.

```sh
firebase emulators:start --only auth,firestore --project demo-beaverrocks-reviews --config Firebase/firebase.json
```

Xcode의 `BEAVERROCKS` 스킴에서 Run 인자 `-ReviewFirebaseEmulator`를 추가하고 Debug 시뮬레이터로 실행한다. 이 인자를 사용하면 Auth는 `127.0.0.1:9099`, Firestore는 `127.0.0.1:8080`에 접속한다.

`ReviewFirebaseIntegrationTests`를 실행하려면 Test 동작에 `-ReviewFirebaseEmulator`와 `-ReviewFirebaseResetEmulatorAuth`를 전달한다. 두 번째 인자는 Keychain의 에뮬레이터 인증 세션을 초기화한다. 비어 있는 에뮬레이터를 다시 시작했을 때는 Run 동작에도 이 인자를 한 번 사용한다. Firebase Auth는 Keychain을 사용하므로 시뮬레이터 빌드의 기본 서명을 사용한다.

## 팀 프로젝트 연결

1. Firebase 콘솔에서 iOS 번들 ID `org.beaverrocks.BEAVERROCKS`를 등록한다.
2. `GoogleService-Info.plist`를 다운로드해 `BEAVERROCKS/`에 둔다. 파일은 Git에서 제외한다.
3. Cloud Firestore와 Firebase Authentication의 익명 로그인을 활성화한다. 대상 프로젝트에서 기존 Firestore 규칙을 사용 중이면 `boothReviews` 규칙과 인덱스를 합친 뒤 배포한다.

`boothReviews` 문서는 `authorUID_gameNo`를 ID로 사용한다. Firebase UID가 같은 사용자는 한 부스에 평론 하나를 작성하거나 수정할 수 있다. `updatedAt`은 서버 시각이며 목록은 최신순으로 표시한다.
