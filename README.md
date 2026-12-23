# Liberpeek

**한국어** | [English](README.en.md)

<img src="docs/banner.png" width="100%" alt="Liberpeek 배너">

Mac에 설치된 서체를 원하는 문구로 미리 보고, 스타일별로 분류해 찾는 macOS 앱입니다.
정식 이름은 **Liberman’s TypeFace Searching System**입니다.

## 기능

- **미리보기**: 입력한 문구를 설치된 모든 서체 패밀리로 보여줍니다. 문구를 비우면 언어별 예시 문장이 표시됩니다.
- **스타일 분류**: Sans Serif, Rounded, Serif, HandWritten, Display, Monospace, Symbol. 자동 분류가 틀린 서체는 직접 고칠 수 있습니다.
- **필터**: 지원 언어(한글, 영문, 일본어, 한자), 굵기·너비(Bold, Light, Condensed), 서체 이름 검색.
- **상세 페이지**: 굵기별 모양, 글자 크기 조절, 서체 파일에 담긴 라이선스 정보.
- **서체 추가**: 메뉴 막대 `File > 현재 사용자에 서체 추가…` 또는 창에 끌어다 놓기(ttf, otf, ttc). 이미 설치된 서체는 건너뛸지 새로 설치할지 선택합니다.
- **화면 모드**: 메뉴 막대 `View`에서 라이트, 다크, 시스템 설정 따르기를 선택합니다.

## 요구 사항

- macOS 14 이상
- 직접 빌드하려면 Swift 5.9 이상(Xcode)

## 다운로드

Apple Silicon Mac용 설치 파일을 [GitHub Releases](https://github.com/libermandev/Liberpeek/releases/latest)에서 내려받습니다.

1. `Liberpeek.dmg`를 내려받아 엽니다.
2. `Liberpeek`을 `Applications` 폴더로 끌어다 놓습니다.
3. 앱은 임시(ad-hoc) 서명만 되어 있고 공증을 받지 않아, 처음 열 때 macOS가 차단합니다. `시스템 설정 > 개인정보 보호 및 보안`에서 `그래도 열기`를 누릅니다.

## 직접 빌드

```bash
git clone https://github.com/libermandev/Liberpeek.git
cd Liberpeek
./build.sh
cp -R Liberpeek.app /Applications/
```

분류 로직 자체 점검:

```bash
swift run Liberpeek --selfcheck
```

## 참고

- 스타일 분류는 서체 이름과 서체 파일의 분류 값을 이용한 추정이라 틀릴 수 있습니다.
- 라이선스 표시는 서체 파일의 정보를 그대로 보여줍니다. 정확한 사용 조건은 제작사에서 확인해 주세요.

## 라이선스

[MIT](LICENSE). 앱의 라이선스이며, 앱에 표시되는 서체에는 각 서체의 라이선스가 적용됩니다.
