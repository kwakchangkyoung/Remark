---
title: GFM 샘플 문서
author: Remark
date: 2026-12-22
tags: markdown, gfm, viewer
description: 디자인과 렌더링을 함께 확인하는 문서
---
# GFM 샘플

이 문서는 Remark 2단계가 GitHub Flavored Markdown과 문서 정보를 바르게 보여주는지 확인하는 샘플입니다. 한글 문단은 어절이 자연스럽게 줄 바꿈되어야 하고, English words도 함께 섞여 있어도 읽기 편해야 합니다.

## 표

| 기능 | 상태 | 비고 |
|---|---:|:---:|
| 표 렌더링 | 완료 | 너비 확인 |
| 체크박스 | 완료 | 입력 불가 |
| 취소선 | 완료 | 아래 확인 |
| front matter | 완료 | 문서 위 표시 |

## 체크박스

- [x] 패키지 구성
- [x] C 브리지 연결
- [x] 비동기 렌더링
- [ ] 다음 단계 검색

## 취소선과 자동 링크

이 부분은 ~~잘못 적은 내용~~ 바르게 고친 내용입니다.

자동 링크: https://github.com/swiftlang/swift-cmark

## 긴 한영 혼용 문단

마크다운 문서를 읽을 때 가장 중요한 것은 단순히 HTML로 변환되었다는 사실이 아니라, 긴 문장을 따라가는 동안 눈이 피로하지 않고 다음 줄로 자연스럽게 이동할 수 있다는 점입니다. Korean text는 어절 단위로 끊겨야 하고 English phrases like asynchronous rendering and progressive enhancement는 단어 안쪽이 강제로 찢어지지 않아야 하며, 화면 폭이 좁아질 때만 필요한 만큼 유연하게 넘겨야 합니다. 특히 기술 문서에는 API 이름, command-line flag, file path, 그리고 설명 문장이 한 문단에 자주 섞이기 때문에 글자 크기와 줄 높이만 맞추는 것으로는 부족합니다. 이 문단은 실제로 창 너비를 줄이거나 다시 넓힐 때 한글 어절과 영어 단어가 어떻게 배치되는지 확인하기 위해 의도적으로 길게 작성했습니다.

## 원본 HTML

<div>
  <p><strong>원본 HTML</strong>은 표시하되 스크립트는 실행되지 않아야 합니다.</p>
</div>

<script>alert('이 스크립트는 무력화되어야 합니다')</script>

## 이미지

![작은 PNG](img.png)

## 링크

- 외부 링크는 기본 브라우저로 열려야 합니다: [Apple](https://www.apple.com)

## 알림 블록

> [!NOTE]
> 기본적인 보충 설명입니다. 링크나 `코드`가 들어가도 문장 흐름이 유지되어야 합니다.

> [!TIP]
> 더 편하게 읽을 수 있는 방법을 알려주는 팁입니다.

> [!IMPORTANT]
> 반드시 확인해야 하는 중요한 내용입니다.

> [!WARNING]
> 잘못 사용하면 문제가 생길 수 있다는 경고입니다.

> [!CAUTION]
> 데이터가 손상될 수 있는 위험한 작업을 설명합니다.

## 코드 블록

```swift
let message = "안녕, Remark"
print(message)

if message.count > 0 {
    print("코드 블록은 가로로 스크롤할 수 있어야 합니다")
}
```

## 각주

각주는 문서 아래에 모입니다.[^first] 같은 각주를 두 번 참조할 수도 있습니다.[^first]

[^first]: 각주 본문입니다. 다시 본문으로 돌아가는 링크가 보여야 합니다.
