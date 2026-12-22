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
python3 -I scripts/live-test.py
```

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
