import AppKit

enum Style: String, CaseIterable, Identifiable {
    case sans = "Sans Serif", rounded = "Rounded", serif = "Serif", script = "HandWritten"
    case display = "Display", mono = "Monospace", symbol = "Symbol"
    var id: String { rawValue }
}

enum Language: String, CaseIterable, Identifiable {
    case ko = "한글", en = "영문", ja = "일본어", zh = "한자"
    var id: String { rawValue }
    var sample: String {
        switch self {
        case .ko: "지식에 매몰되어서는 안된다."
        case .en: "Lorem Ipsum"
        case .ja: "いろはにほへと ちりぬるを"
        case .zh: "天地玄黃 宇宙洪荒"
        }
    }
    var probe: String {
        switch self {
        case .ko: "가한글"
        case .en: "Aaz"
        case .ja: "あア"
        case .zh: "天地中"
        }
    }
}

enum Trait: String, CaseIterable, Identifiable {
    case bold = "Bold 있음", light = "Light 있음", condensed = "Condensed 있음"
    var id: String { rawValue }
}

struct Face: Identifiable, Hashable {
    let id: String // PostScript name
    let style: String
    let weight: Int
    let traits: UInt

    func has(_ t: Trait) -> Bool {
        switch t {
        case .bold: weight >= 9
        case .light: weight <= 3
        case .condensed: traits & 64 != 0 || style.range(of: "condensed|narrow|compressed", options: [.regularExpression, .caseInsensitive]) != nil
        }
    }
}

struct Family: Identifiable {
    let id: String // family name
    let faces: [Face]
    let base: Face
    let coverage: CharacterSet
    let languages: Set<Language>
    let traits: Set<Trait>
    let auto: Style

    /// The face to preview under a weight/width filter: upright and normal width first, then the plainest weight.
    func face(for trait: Trait?) -> Face {
        guard let trait else { return base }
        let target = switch trait { case .bold: 9; case .light: 3; case .condensed: 5 }
        func rank(_ f: Face) -> (Int, Int, Int) {
            (Int(f.traits & 1), trait != .condensed && f.has(.condensed) ? 1 : 0, abs(f.weight - target))
        }
        return faces.filter { $0.has(trait) }.min { rank($0) < rank($1) } ?? base
    }

    func covers(_ text: String) -> Bool {
        text.unicodeScalars.allSatisfy { $0.properties.isWhitespace || coverage.contains($0) }
    }

    func sample(preferred: Language?) -> String {
        (preferred ?? [.ko, .ja, .zh, .en].first(where: languages.contains) ?? .en).sample
    }
}

// shortcut: name + CoreText class heuristics, misfiles some fonts; the user's override fixes those.
func classify(name: String, traits: UInt32) -> Style {
    let n = name.lowercased()
    let cls = traits >> 28
    func has(_ pattern: String) -> Bool { n.range(of: pattern, options: .regularExpression) != nil }
    if cls == 12 || has("symbol|dingbat|webdings|wingdings|emoji|ornament|braille") { return .symbol }
    if traits & 1024 != 0 || has("mono|courier|menlo|monaco|\\bcode\\b") { return .mono }
    if has("rounded|maru|丸") { return .rounded }
    if cls == 10 || has("script|hand|brush|pen\\b|cursive|gungsuh|궁서|손글씨|필기|chalk|marker|noteworthy|zapfino") { return .script }
    if !has("sans") && ((1...7).contains(cls) || has("serif|myeongjo|명조|mincho|batang|바탕|songti|ming|times|georgia|garamond|baskerville|didot|palatino")) { return .serif }
    if cls == 9 || has("display|poster|impact|stencil|copperplate|papyrus|black\\b") { return .display }
    return .sans
}

func loadFamilies() -> [Family] {
    let manager = NSFontManager.shared
    // CoreText's list, not NSFontManager's: the latter lags behind a font that was just added
    return (CTFontManagerCopyAvailableFontFamilyNames() as! [String]).filter { !$0.hasPrefix(".") }.compactMap { name -> Family? in
        let faces = (manager.availableMembers(ofFontFamily: name) ?? []).compactMap { m -> Face? in
            guard let ps = m[0] as? String, let style = m[1] as? String,
                  let weight = m[2] as? Int, let traits = m[3] as? UInt else { return nil }
            return Face(id: ps, style: style, weight: weight, traits: traits)
        }
        // regular upright if there is one (trait 1 = italic)
        guard let base = faces.first(where: { $0.weight == 5 && $0.traits & 1 == 0 }) ?? faces.first,
              let font = NSFont(name: base.id, size: 12) else { return nil }
        let coverage = CTFontCopyCharacterSet(font) as CharacterSet
        let languages = Set(Language.allCases.filter { $0.probe.unicodeScalars.allSatisfy(coverage.contains) })
        let traits = Set(Trait.allCases.filter { t in faces.contains { $0.has(t) } })
        return Family(id: name, faces: faces, base: base, coverage: coverage, languages: languages, traits: traits,
                      auto: classify(name: name, traits: CTFontGetSymbolicTraits(font).rawValue))
    }
    .sorted { $0.id.localizedCaseInsensitiveCompare($1.id) == .orderedAscending }
}

let fontExtensions = ["ttf", "otf", "ttc"]
let userFonts = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Fonts")

private func postScriptNames(_ url: URL) -> Set<String> {
    let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor] ?? []
    return Set(descriptors.compactMap { CTFontDescriptorCopyAttribute($0, kCTFontNameAttribute) as? String })
}

/// Copies font files into the user's font folder. For one that is already installed `replace` decides:
/// false skips it, true installs it and moves the user's older copy to the Trash.
func installFonts(_ urls: [URL], into folder: URL = userFonts, replace: (String) -> Bool)
    -> (added: [String], skipped: [String], failed: [String]) {
    let files = FileManager.default
    var added: [String] = [], skipped: [String] = [], failed: [String] = []
    for url in urls {
        let name = url.lastPathComponent
        guard fontExtensions.contains(url.pathExtension.lowercased()) else {
            failed.append("\(name): TTF, OTF, TTC만 추가할 수 있습니다.")
            continue
        }
        let names = postScriptNames(url)
        guard !names.isEmpty else {
            failed.append("\(name): 서체 파일을 읽을 수 없습니다.")
            continue
        }
        // picking a file that is itself the installed copy must never trash it
        if url.resolvingSymlinksInPath().path.hasPrefix(folder.resolvingSymlinksInPath().path + "/") {
            skipped.append(name)
            continue
        }
        let mine = ((try? files.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [])
            .filter { fontExtensions.contains($0.pathExtension.lowercased()) }
            .map { (url: $0, names: postScriptNames($0)) }
            .filter { !$0.names.isDisjoint(with: names) }
        let installed = Set(CTFontManagerCopyAvailablePostScriptNames() as! [String])
        if (!mine.isEmpty || !installed.isDisjoint(with: names)) && !replace(name) {
            skipped.append(name)
            continue
        }
        var trashed: [(from: URL, to: URL)] = []
        do {
            try files.createDirectory(at: folder, withIntermediateDirectories: true)
            // only files holding nothing but these fonts: a collection with other faces stays
            for old in mine where old.names.isSubset(of: names) {
                CTFontManagerUnregisterFontsForURL(old.url as CFURL, .process, nil)
                var moved: NSURL?
                try files.trashItem(at: old.url, resultingItemURL: &moved)
                if let moved { trashed.append((old.url, moved as URL)) }
            }
            var target = folder.appendingPathComponent(name)
            var n = 2
            while files.fileExists(atPath: target.path) { // a different font under the same file name
                target = folder.appendingPathComponent("\(url.deletingPathExtension().lastPathComponent) \(n).\(url.pathExtension)")
                n += 1
            }
            try files.copyItem(at: url, to: target)
            // makes it usable in this run; fails harmlessly if macOS has already picked it up
            CTFontManagerRegisterFontsForURL(target as CFURL, .process, nil)
            added.append(name)
        } catch {
            for file in trashed { try? files.moveItem(at: file.to, to: file.from) }
            failed.append("\(name): \(error.localizedDescription)")
        }
    }
    return (added, skipped, failed)
}

/// What the font file says about itself; nil where it says nothing.
func licenseInfo(_ postScript: String) -> [(label: String, value: String?)] {
    let font = CTFontCreateWithName(postScript as CFString, 12, nil)
    return [("저작권", kCTFontCopyrightNameKey), ("제작사", kCTFontManufacturerNameKey),
            ("라이선스", kCTFontLicenseNameKey), ("링크", kCTFontLicenseURLNameKey)].map { label, key in
        let value = CTFontCopyName(font, key) as String?
        return (label, value?.isEmpty == false ? value : nil)
    }
}

/// Only web addresses become links: the text comes from the font file.
func webURL(_ text: String) -> URL? {
    let address = text.hasPrefix("www.") ? "https://" + text : text
    guard address.hasPrefix("https://") || address.hasPrefix("http://") else { return nil }
    return URL(string: address)
}

/// `Liberpeek --selfcheck`
func selfCheck() {
    precondition(classify(name: "PT Sans", traits: 0) == .sans)
    precondition(classify(name: "Nanum Myeongjo", traits: 0) == .serif)
    precondition(classify(name: "Menlo", traits: 0) == .mono)
    precondition(classify(name: "Wingdings 2", traits: 0) == .symbol)
    let all = loadFamilies()
    guard let gothic = all.first(where: { $0.id == "Apple SD Gothic Neo" }) else { fatalError("system font missing") }
    precondition(gothic.covers("가나다 ABC") && gothic.sample(preferred: nil) == Language.ko.sample)
    precondition(!(all.first { $0.id == "Menlo" }?.covers("가") ?? false))
    precondition(gothic.face(for: nil) == gothic.base)
    precondition(gothic.face(for: .bold).has(.bold) && gothic.face(for: .light).has(.light))
    let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: temp) }
    let source = temp.appendingPathComponent("source")
    try! FileManager.default.createDirectory(at: source, withIntermediateDirectories: true)
    let broken = source.appendingPathComponent("broken.ttf")
    try! Data("not a font".utf8).write(to: broken)
    let target = temp.appendingPathComponent("target")
    let rejected = installFonts([broken, source.appendingPathComponent("a.woff")], into: target) { _ in false }
    precondition(rejected.added.isEmpty && rejected.failed.count == 2)
    let duplicate = installFonts([URL(fileURLWithPath: "/System/Library/Fonts/Monaco.ttf")], into: target) { _ in false }
    precondition(duplicate.skipped == ["Monaco.ttf"] && duplicate.added.isEmpty)
    precondition(webURL("www.example.com")?.scheme == "https" && webURL("file:///etc/hosts") == nil)
    precondition(licenseInfo("AppleSDGothicNeo-Regular").count == 4)
    print("selfcheck ok: \(all.count) families")
}
