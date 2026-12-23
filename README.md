# Remark

Remark는 마크다운 파일을 빠르게 열어 보고, 저장 중인 문서의 변화를 실시간으로 따라가는 macOS 마크다운 뷰어입니다.

![검색 화면](docs/remark-search-light.png)
![목차 다크 모드](docs/remark-toc-dark.png)

## 기능

- GitHub Flavored Markdown 렌더링(표, 작업 목록, 취소선, 알림 블록 등)
- 파일 저장 시 부분 DOM 갱신과 스크롤 위치 유지
- 추가·수정·삭제 위치 표시, 변경 이동과 변경 확인
- 제목 목차, 현재 위치 강조, 변경된 구간 점 표시
- 체크리스트 진행률 집계
- 문서 검색(CSS Highlight 기반)
- 확대/축소 상태 저장
- `.md`, `.markdown` 파일 연결(Viewer, Alternate)
- 라이트/다크 모드

## 단축키

| 단축키 | 동작 |
|---|---|
| ⌘O | 마크다운 파일 열기 |
| ⌘W | 창 닫기 |
| ⌘F | 검색 열기 |
| Enter 또는 ⌘G | 다음 일치 |
| ⇧Enter 또는 ⇧⌘G | 이전 일치 |
| Esc | 검색 닫기 |
| ⌃⌘S | 목차 표시/숨기기 |
| ⌥⌘↓ | 다음 변경 |
| ⌥⌘↑ | 이전 변경 |
| ⌘↩ | 변경 확인 |
| ⌘+ | 확대 |
| ⌘- | 축소 |
| ⌘0 | 기본 크기 |

## 빌드

macOS 14 이상과 Xcode/Swift 도구가 필요합니다. 저장소 루트에서 실행합니다.

```sh
scripts/make-app.sh
```

결과 앱은 `build/Remark.app`에 만들어집니다. 아이콘을 다시 만들 때는 다음을 실행합니다.

```sh
swift scripts/make-icon.swift
```

## 테스트

```sh
swift test
node Tests/js/viewer-diff-test.js
node Tests/js/viewer-update-test.js
node Tests/js/viewer-toc-test.js
node Tests/js/viewer-search-test.js
python3 -I scripts/e2e-changes.py
python3 -I scripts/e2e-update.py
python3 -I scripts/live-test.py
```

## 자동 업데이트와 릴리즈

Remark는 Sparkle 2로 자동 업데이트를 확인합니다. 앱 메뉴의 `업데이트 확인…`에서 즉시 확인할 수 있고, 자동 확인은 하루 간격의 Sparkle 기본 주기를 사용합니다. `SUEnableAutomaticChecks`를 Info.plist에 넣었으므로 첫 실행 때 별도의 허용 창을 띄우지 않습니다. 업데이트 피드는 GitHub 릴리즈의 `appcast.xml`이며, 릴리스 빌드에는 ATS 예외를 넣지 않습니다.

### 키 준비와 백업

업데이트 zip은 Sparkle EdDSA 개인 키로 서명합니다. 개인 키는 이 Mac 키체인의 `app.remark.Remark` 계정에만 두고 저장소에 넣지 않습니다. 처음 한 번 또는 공개 키 파일을 다시 만들 때 다음을 실행합니다.

```sh
scripts/sparkle-keys.sh
```

이 스크립트는 키가 이미 있으면 새로 만들지 않고 공개 키만 `Resources/sparkle-public-key.txt`에 씁니다. 다른 계정이나 기본 Sparkle 계정의 키는 바꾸지 않습니다.

개인 키 백업은 다음처럼 내보내서 오프라인이나 암호화된 안전한 위치에 보관합니다.

```sh
.build/artifacts/sparkle/Sparkle/bin/generate_keys --account app.remark.Remark -x <백업-파일>
```

백업 파일은 비밀번호와 같은 비밀 값이므로 절대 커밋하지 않습니다. **개인 키를 잃어버리면 기존 사용자에게 보내는 새 업데이트를 서명할 수 없습니다.** 다른 Mac으로 옮길 때는 `-f <백업-파일>`로 가져옵니다.

### 버전 규칙

`scripts/make-app.sh [버전]`의 버전은 `CFBundleShortVersionString`이 되며 기본값은 `0.1.0`입니다. `CFBundleVersion`은 단조 증가하는 정수여야 하므로 기본적으로 `git rev-list --count HEAD`를 사용합니다. 같은 커밋을 다시 포장하면 같은 빌드 번호가 되므로, 실제 릴리즈는 항상 새 커밋에서 실행합니다. 테스트나 불가피한 경우에만 `REMARK_BUILD_NUMBER`를 지정할 수 있으며 이때도 이전 릴리즈보다 큰 정수여야 합니다.

### 릴리즈 만들기

작업 트리가 깨끗한 상태에서 실행합니다.

```sh
scripts/release.sh 0.1.0 릴리즈-노트.md
```

릴리즈 노트 파일은 생략할 수 있습니다. 스크립트는 앱을 빌드하고 `Remark-<버전>.zip`, `appcast.xml`, 노트를 `build/release/<버전>/`에 만듭니다. `--publish`가 없으면 GitHub에 아무것도 쓰지 않고 실행할 `git tag`, `git push`, `gh release create` 명령만 출력합니다. 실제로 공개할 때만 다음처럼 실행합니다.

```sh
scripts/release.sh 0.1.0 릴리즈-노트.md --publish
```

`REMARK_SIGN_IDENTITY`가 Developer ID Application 인증서이고 `REMARK_NOTARY_PROFILE`이 있으면 zip을 만들기 전에 notarytool 공증과 스테이플을 먼저 수행합니다.

### ad-hoc 서명의 한계

현재 기본 빌드는 Developer ID가 없는 ad-hoc 서명입니다. 처음 설치한 사용자는 Finder에서 앱을 우클릭하고 `열기`를 선택해 Gatekeeper 확인을 한 번 통과해야 합니다. 또한 ad-hoc + Hardened Runtime 조합에서는 Sparkle 프레임워크를 불러오기 위해 `com.apple.security.cs.disable-library-validation` 엔타이틀먼트가 필요합니다. `make-app.sh`는 이 엔타이틀먼트를 ad-hoc 서명일 때만 넣고 Developer ID 서명일 때는 넣지 않습니다. Developer ID로 전환할 때는 이 예외가 남지 않았는지 `codesign -d --entitlements - build/Remark.app`로 확인해야 합니다.

## DMG, 서명과 공증

DMG는 다음 명령으로 만듭니다.

```sh
scripts/make-dmg.sh
```

`scripts/make-app.sh`는 `REMARK_SIGN_IDENTITY`가 있으면 그 인증서로 서명하고, 없으면 Hardened Runtime을 사용하는 ad-hoc 서명을 적용합니다. 배포용 서명과 공증은 Developer ID Application 인증서와 notarytool 키체인 프로필을 준비한 뒤 다음처럼 실행합니다.

```sh
export REMARK_SIGN_IDENTITY='Developer ID Application: 이름 (팀ID)'
export REMARK_NOTARY_PROFILE='프로필이름'
scripts/notarize.sh
```

키체인 프로필은 `xcrun notarytool store-credentials`로 만듭니다. 이 저장소의 공증 스크립트는 DMG 제출, 대기, 스테이플, Gatekeeper 확인까지 한 번에 수행합니다.

## 라이선스

미정
