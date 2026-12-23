# Liberpeek

[한국어](README.md) | **English**

<img src="docs/banner.png" width="100%" alt="Liberpeek banner">

A macOS app that previews the fonts installed on your Mac with your own text and sorts them by style.
Its full name is **Liberman’s TypeFace Searching System**.

The app's interface is in Korean.

## Features

- **Preview**: shows your text in every installed font family. When the field is empty, a sample sentence for the font's language is shown.
- **Style groups**: Sans Serif, Rounded, Serif, HandWritten, Display, Monospace, Symbol. You can correct a font that was classified wrongly.
- **Filters**: supported language (Korean, English, Japanese, Chinese characters), weight and width (Bold, Light, Condensed), and font name search.
- **Detail page**: every weight, adjustable size, and the license information stored in the font file.
- **Add fonts**: menu bar `File > 현재 사용자에 서체 추가…` (add fonts for the current user), or drop files on the window (ttf, otf, ttc). For fonts already installed, you choose to skip or install again.
- **Appearance**: choose Light, Dark, or follow the system from the `View` menu.

## Requirements

- macOS 14 or later
- Swift 5.9 or later (Xcode) to build from source

## Download

Get the installer for Apple Silicon Macs from [GitHub Releases](https://github.com/libermandev/Liberpeek/releases/latest).

1. Download and open `Liberpeek.dmg`.
2. Drag `Liberpeek` to the `Applications` folder.
3. The app is only ad-hoc signed and not notarized, so macOS blocks it the first time. Click `Open Anyway` in `System Settings > Privacy & Security`.

## Build from source

```bash
git clone https://github.com/libermandev/Liberpeek.git
cd Liberpeek
./build.sh
cp -R Liberpeek.app /Applications/
```

Self-check of the classification logic:

```bash
swift run Liberpeek --selfcheck
```

## Notes

- Style classification is a guess from the font name and the class value in the font file, so it can be wrong.
- License information is shown as stored in the font file. Check the maker's terms of use.

## License

[MIT](LICENSE). This covers the app. Each font shown in the app keeps its own license.
