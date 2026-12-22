# GFM 샘플

이 문서는 Remark 1단계가 GitHub Flavored Markdown을 바르게 보여주는지 확인하는 샘플입니다. 한글 문단은 어절이 자연스럽게 줄 바꿈되어야 하고, English words도 함께 섞여 있어도 읽기 편해야 합니다.

## 표

| 기능 | 상태 | 비고 |
|---|---:|:---:|
| 표 렌더링 | 완료 | 너비 확인 |
| 체크박스 | 완료 | 입력 불가 |
| 취소선 | 완료 | 아래 확인 |

## 체크박스

- [x] 패키지 구성
- [x] C 브리지 연결
- [ ] 다음 단계 디자인

## 취소선과 자동 링크

이 부분은 ~~잘못 적은 내용~~ 바르게 고친 내용입니다.

자동 링크: https://github.com/swiftlang/swift-cmark

## 각주

각주는 문서 아래에 모입니다.[^first] 같은 각주를 두 번 참조할 수도 있습니다.[^first]

[^first]: 각주 본문입니다. 다시 본문으로 돌아가는 링크가 보여야 합니다.

## 원본 HTML

<div>
  <p><strong>원본 HTML</strong>은 표시하되 스크립트는 실행되지 않아야 합니다.</p>
</div>

<script>alert('이 스크립트는 무력화되어야 합니다')</script>

## 이미지

![작은 PNG](img.png)

## 코드 블록

```swift
let message = "안녕, Remark"
print(message)
```

## 링크

- 외부 링크는 기본 브라우저로 열려야 합니다: [Apple](https://www.apple.com)
