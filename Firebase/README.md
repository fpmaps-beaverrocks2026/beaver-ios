# 부스 평론 Firebase 연결

## 로컬 에뮬레이터

레포 루트에서 Firestore 에뮬레이터를 실행한다. 기존 익명 세션의 이전도 확인할 때는 `--only auth,firestore`로 실행한다.

```sh
firebase emulators:start --only firestore --project demo-beaverrocks-reviews --config Firebase/firebase.json
```

Xcode의 `BEAVERROCKS` 스킴의 Run 동작에 `-ReviewFirebaseEmulator`를 전달하고 Debug 시뮬레이터로 실행한다. Firestore는 `127.0.0.1:8080`, Auth 에뮬레이터는 `127.0.0.1:9099`를 사용한다. 포트나 에뮬레이터 프로젝트가 다르면 Run 또는 Test 동작에 `REVIEW_FIRESTORE_PORT`, `REVIEW_FIREBASE_AUTH_PORT`, `REVIEW_FIREBASE_PROJECT_ID`를 설정한다.

`ReviewFirebaseIntegrationTests`를 실행하려면 Test 동작에 `-ReviewFirebaseEmulator`와 `-ReviewFirebaseResetEmulatorAuth`를 전달한다. 두 번째 인자는 에뮬레이터의 로컬 Auth 세션을 비운다. 수정 키는 Keychain에 저장되므로 시뮬레이터 빌드의 기본 서명을 사용한다.

규칙 테스트는 에뮬레이터에만 쓰며 레포 루트에서 실행한다.

```sh
npm --prefix Firebase/rules-tests install
firebase emulators:exec --only firestore --project demo-beaverrocks-reviews --config Firebase/firebase.json 'npm --prefix Firebase/rules-tests test'
```

## 팀 프로젝트 연결

1. Firebase 콘솔에서 iOS 번들 ID `org.beaverrocks.BEAVERROCKS`를 등록한다.
2. `GoogleService-Info.plist`를 다운로드해 `BEAVERROCKS/`에 둔다. 파일은 Git에서 제외한다.
3. Cloud Firestore를 설정하고 대상 프로젝트의 규칙과 인덱스를 확인한다. 다른 기능이 함께 쓰는 프로젝트라면 배포 전에 규칙을 병합한다.

## 저장 및 이전

앱은 로그인 없이 평론을 등록·조회·수정·삭제한다. 새 문서 경로는 `boothReviews/<소문자 UUID>`다. `authorUID`에는 기기에 한 번 생성한 작성자 ID를 사용한다. 닉네임은 일반 텍스트인 `authorName`으로 저장하며, 값이 없으면 익명으로 표시한다. 별점 1~5점은 `score`에 20~100점으로 저장한다. 목록은 서버 시각인 `updatedAt` 기준 최신순으로 표시한다.

앱은 첫 전송 전에 부스 번호, 평론 ID와 32바이트 랜덤 수정 키를 Keychain에 저장하고, 재시도할 때 같은 ID와 키를 사용한다. 등록·수정 트랜잭션은 `boothReviewEditKeys/<평론 ID>`에 키와 서버 제출 시각을 쓰고, 공개 평론 문서에는 키의 SHA-256 소문자 16진수 해시만 남긴다. 규칙은 이번 트랜잭션에 제출된 키인지 확인하고 기존 해시와 대조한다. 키 컬렉션은 앱에서 읽거나 나열할 수 없다.

서버가 저장 트랜잭션을 확인하면 앱은 평론 내용과 ID를 기기에 저장하고 완료 화면을 연다. 같은 부스를 다시 작성하면 기기에 저장된 ID를 사용한다. 공개 목록의 내 평론 표시는 기기에 저장된 평론 ID를 기준으로 한다. 완료 화면의 정보 아이콘에서 프로젝트 ID와 문서 경로를 확인할 수 있다.

앱 시작 또는 목록 조회 시 기기에 유효한 기존 익명 세션이 있으면 해당 UID를 작성자 ID로 저장한 뒤, 그 UID의 기존 평론에 수정 키를 등록한다. 이전은 원래 문서 ID, 본문, 게시 시각을 유지한다. 이미 이전된 글은 기기의 키가 일치하면 다시 로컬 목록에 넣고, 전체 이전을 마치면 로컬 세션에서 로그아웃한다. 실패하면 세션을 유지하고 다음 조회나 실행에서 다시 시도한다. 기존 세션이 사라진 기기에서는 이전 평론의 수정 권한을 복구할 수 없다.

`monitorConsent`는 행사 당일 앱 부스의 대형 모니터에 닉네임과 평론을 실시간으로 표시하는 데 대한 동의다. 앱 목록은 동의 여부와 관계없이 평론을 보여주고, 행사 모니터는 `monitorConsent == true`인 문서만 구독한다.

## 게시 검증, 신고 및 삭제

Firestore 규칙은 평론 형식, 키 증명, 운영 보류 및 작성자 ID별 게시 차단을 확인한다. 앱의 `ReviewContentFilter`는 닉네임과 본문의 비속어를 `***`로 치환하고, 전화번호와 이메일 주소가 있으면 제거 안내를 표시한다.

- 평론의 `⋯` 메뉴에서 신고하면 신고 사유, 부스 번호와 평론 ID를 채운 메일을 `hello@plusminus-zero.com`에 보낼 수 있다. 작성자 차단은 해당 기기의 평론 목록에 적용된다.
- 평론 목록의 내 글 카드와 `부스 상세 → 내 평론` 카드의 쓰레기통 버튼에서 글 하나를 삭제할 수 있다. 삭제 트랜잭션은 수정 키를 증명하고 공개 평론을 제거한다.
- `나의 기록 → 평론 설정`의 `내 평론 모두 삭제`에서 기기에 수정 키가 있는 평론을 삭제한다. 서버에서 삭제를 확인한 글부터 기기의 저장 내용과 키를 정리한다. 같은 화면에서 차단한 작성자도 해제할 수 있다.

### 신고 처리

Firebase 운영 권한을 가진 계정의 Application Default Credentials를 사용한다. 운영 프로젝트 ID를 명시하고 `Firebase/functions`에서 실행한다. 처음 실행할 때는 해당 폴더에서 `npm ci`를 실행한다.

```sh
export GOOGLE_CLOUD_PROJECT=beaver-rocks
npm run moderate -- hide <reviewID>
npm run moderate -- release <reviewID>
npm run moderate -- block <authorUID>
```

`hide`는 평론을 공개 목록에서 내리고 운영 보류에 보관한다. `release`는 보류를 해제한다. `block`은 해당 작성자 ID로 게시된 글을 내리고 이후 게시를 막는다. 새 UUID와 기존 문서 ID를 모두 사용할 수 있다. 작성자 ID는 기기가 제출하는 값이라 기기 ID를 새로 만드는 요청까지 같은 작성자로 식별할 수는 없다.

### 배포 및 확인

무료 Spark 프로젝트 `beaver-rocks`에는 Firestore 규칙만 배포한다. 새 앱으로 평론을 등록하기 전에 레포 루트에서 다음 명령을 실행한다. 규칙 배포 후 평론을 등록·수정·삭제하려면 수정 키를 지원하는 앱 버전이 필요하다.

```sh
firebase deploy --only firestore:rules --project beaver-rocks --config Firebase/firebase.json
```

운영 CLI와 기존 서버 구현은 `Firebase/functions/`에 있다. 운영 CLI는 Firestore를 사용한다.
