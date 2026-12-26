# Remark

Remark는 마크다운 파일을 빠르게 열어 보고, 저장 중인 문서의 변화를 실시간으로 따라가는 macOS 마크다운 뷰어입니다.

**[⬇ Remark 내려받기 (DMG)](https://github.com/kwakchangkyoung/Remark/releases/latest/download/Remark.dmg)** · macOS 14 이상, Apple Silicon/Intel · [설치 방법](#설치)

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
- 자동 업데이트(Sparkle, GitHub 릴리즈)

## 설치

### 요구 사항

- macOS 14(Sonoma) 이상
- Apple Silicon 또는 Intel 프로세서를 사용하는 Mac

### 1. 내려받기

**[Remark.dmg 내려받기](https://github.com/kwakchangkyoung/Remark/releases/latest/download/Remark.dmg)**를 누르면 최신 버전을 바로 받습니다.

[릴리즈 페이지](https://github.com/kwakchangkyoung/Remark/releases/latest)의 **Assets**에서 받아도 됩니다. `Remark-<버전>.zip`도 같은 앱이고, `appcast.xml`은 자동 업데이트용 파일이라 받을 필요가 없습니다.

### 2. 응용 프로그램 폴더로 옮기기

1. 내려받은 `Remark.dmg`를 더블클릭합니다.
2. 열린 창에서 **Remark** 아이콘을 옆의 **Applications** 폴더 아이콘 위로 끌어다 놓습니다.
3. Finder 사이드바에서 **Remark** 디스크 옆의 꺼내기(⏏) 버튼을 누르고, `Remark.dmg` 파일은 지워도 됩니다.

zip을 받았다면 더블클릭해 압축을 푼 뒤 `Remark.app`을 Finder 사이드바의 **응용 프로그램**(`/Applications`) 폴더로 끌어다 놓습니다.

DMG 창이나 다운로드 폴더에서 바로 실행하면 macOS가 앱을 임시 위치에서 실행하기 때문에 자동 업데이트가 제대로 동작하지 않을 수 있습니다. 반드시 옮긴 뒤 실행하세요.

### 3. 처음 실행하기 (Gatekeeper 허용)

Remark는 아직 Apple 공증을 받지 않은 빌드입니다. 그래서 처음 실행할 때 macOS가 앱을 막습니다. 아래 과정은 **처음 한 번만** 하면 됩니다.

**macOS 15(Sequoia) 이상**

1. 응용 프로그램 폴더에서 `Remark.app`을 더블클릭합니다.
2. "Apple은 'Remark'에 악성 코드가 없음을 확인할 수 없습니다"라는 창이 나오면 **완료**를 누릅니다. 휴지통으로 이동은 누르지 않습니다.
3. **시스템 설정 › 개인정보 보호 및 보안**을 열고 아래쪽 **보안** 항목으로 내려갑니다.
4. "'Remark'이(가) 차단되었습니다" 옆의 **그래도 열기**를 누릅니다.
5. 다시 나오는 확인 창에서 **그래도 열기**를 누르고 Mac 암호(또는 Touch ID)를 입력합니다.

**macOS 14(Sonoma)**

1. 응용 프로그램 폴더에서 `Remark.app`을 **우클릭**(또는 Control-클릭)하고 **열기**를 선택합니다.
2. 확인 창에서 다시 **열기**를 누릅니다.

**터미널을 쓰는 방법**

위 과정 대신 터미널에서 다운로드 격리 속성을 지워도 됩니다.

```sh
xattr -dr com.apple.quarantine /Applications/Remark.app
```

### 4. 마크다운 파일 열기

- Finder에서 `.md` 파일을 우클릭하고 **다음으로 열기 › Remark**를 선택합니다.
- 실행 중인 Remark에서 `⌘O`로 파일을 고릅니다.
- Dock의 Remark 아이콘이나 창 위로 파일을 끌어다 놓습니다.

### 5. 기본 앱으로 지정하기 (선택)

`.md` 파일을 더블클릭할 때 항상 Remark로 열리게 하는 방법입니다.

- **처음 실행할 때:** Applications 폴더에 설치한 Remark를 처음 열면 기본 앱으로 쓸지 한 번 묻습니다. **기본 앱으로 사용**을 누르면 `.md`와 `.markdown` 파일이 모두 Remark로 열립니다.
- **나중에 바꾸려면:** 메뉴 막대에서 **Remark › Remark를 .md 기본 앱으로 설정**을 선택합니다.
- **Finder에서 직접 바꾸려면:** `.md` 파일을 선택하고 `⌘I`(정보 가져오기)를 누른 뒤, **다음으로 열기**에서 **Remark**를 고르고 **모두 변경…**을 누릅니다.

### 업데이트

Remark는 하루에 한 번 GitHub 릴리즈에서 새 버전을 확인합니다. 새 버전이 있으면 알림 창이 뜨고, **업데이트 설치**를 누르면 내려받아 교체한 뒤 다시 실행합니다. 바로 확인하려면 메뉴에서 **Remark › 업데이트 확인…**을 선택합니다. 업데이트는 서명을 확인한 뒤 설치되며, 업데이트할 때는 Gatekeeper 허용 과정을 다시 거치지 않습니다.

### 삭제

1. Remark를 종료하고 응용 프로그램 폴더의 `Remark.app`을 휴지통으로 옮깁니다.
2. 설정(확대 비율, 목차 표시 여부, 업데이트 확인 기록)까지 지우려면 터미널에서 다음을 실행합니다.

```sh
defaults delete app.remark.Remark
rm -rf ~/Library/Caches/app.remark.Remark
```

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

작업 트리가 깨끗한 상태에서 실행합니다. 결과물은 Sparkle 업데이트용 `Remark-<버전>.zip`과 `appcast.xml`, 그리고 처음 설치용 `Remark.dmg`입니다. DMG는 이름이 고정되어 있어서 `releases/latest/download/Remark.dmg` 링크가 항상 최신 버전을 가리킵니다.

```sh
scripts/release.sh 0.1.0 릴리즈-노트.md
```

릴리즈 노트 파일은 생략할 수 있습니다. 스크립트는 앱을 빌드하고 `Remark-<버전>.zip`, `Remark.dmg`, `appcast.xml`, 노트를 `build/release/<버전>/`에 만듭니다. `--publish`가 없으면 GitHub에 아무것도 쓰지 않고 실행할 `git tag`, `git push`, `gh release create` 명령만 출력합니다. 실제로 공개할 때만 다음처럼 실행합니다.

```sh
scripts/release.sh 0.1.0 릴리즈-노트.md --publish
```

`REMARK_SIGN_IDENTITY`가 Developer ID Application 인증서이고 `REMARK_NOTARY_PROFILE`이 있으면 zip을 만들기 전에 앱을, DMG를 만든 뒤에 DMG를 notarytool로 공증하고 스테이플합니다.

### ad-hoc 서명의 한계

현재 기본 빌드는 Developer ID가 없는 ad-hoc 서명입니다. 처음 설치한 사용자는 Gatekeeper 확인을 한 번 통과해야 합니다(방법은 [설치](#3-처음-실행하기-gatekeeper-허용) 참고). 또한 ad-hoc + Hardened Runtime 조합에서는 Sparkle 프레임워크를 불러오기 위해 `com.apple.security.cs.disable-library-validation` 엔타이틀먼트가 필요합니다. `make-app.sh`는 이 엔타이틀먼트를 ad-hoc 서명일 때만 넣고 Developer ID 서명일 때는 넣지 않습니다. Developer ID로 전환할 때는 이 예외가 남지 않았는지 `codesign -d --entitlements - build/Remark.app`로 확인해야 합니다.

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
