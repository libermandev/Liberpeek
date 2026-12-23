import SwiftUI
import UniformTypeIdentifiers

private func gray(_ value: Int, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(value) / 255, green: CGFloat(value) / 255, blue: CGFloat(value) / 255, alpha: alpha)
}
private func adaptive(_ light: NSColor, _ dark: NSColor) -> Color {
    Color(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light })
}
private let ink = adaptive(gray(0), gray(0xED))
private let pageColor = adaptive(gray(0xE9), gray(0x0D))
private let boxColor = adaptive(gray(0xFF), gray(0x1A))
private let sideColor = adaptive(gray(0xFF, 0.55), gray(0x17))
private let rowHover = adaptive(gray(0xFF, 0.5), gray(0xFF, 0.05))
private let selectedColor = adaptive(gray(0, 0.08), gray(0xED, 0.12))
private let footColor = adaptive(gray(0xE5), gray(0x2B))
private let hairline = ink.opacity(0.14)

enum Appearance: String, CaseIterable {
    case light = "라이트 모드", dark = "다크 모드", system = "자동 (시스템 설정)"

    // set on the app, so menus, alerts and the file picker follow too; nil = follow the system
    func apply() {
        NSApp.appearance = switch self {
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        case .system: nil
        }
    }
}
private func ui(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
    .custom("Apple SD Gothic Neo", fixedSize: size).weight(weight)
}
private func face(_ f: Face, _ size: CGFloat) -> Font { .custom(f.id, fixedSize: size) }

@main
struct LiberpeekApp: App {
    @StateObject private var model = Model()
    @AppStorage("appearance") private var appearance = Appearance.light

    init() {
        if CommandLine.arguments.contains("--selfcheck") { selfCheck(); exit(0) }
    }

    var body: some Scene {
        Window("Liberpeek", id: "main") {
            ContentView(model: model)
                .frame(width: 1280)
                .frame(maxHeight: .infinity, alignment: .top)
                .background(pageColor)
                .foregroundStyle(ink)
                .font(ui(13))
                .tint(ink)
                .onAppear { appearance.apply() }
                .onChange(of: appearance) { appearance.apply() }
                .ignoresSafeArea()
                // the hidden title bar still adds its 28pt to the window, so ask for that much less
                .frame(width: 1280, height: 800 - 28)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .commands {
            CommandGroup(before: .toolbar) {
                Picker("화면 모드", selection: $appearance) {
                    ForEach(Appearance.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.inline)
            }
            CommandGroup(replacing: .newItem) {
                Button("현재 사용자에 서체 추가…") { model.chooseFonts() }
            }
        }
    }
}

final class Model: ObservableObject {
    @Published var families = loadFamilies()
    @Published var style: Style? // nil = All
    @Published var languages: Set<Language> = []
    @Published var trait: Trait? // one at a time, also picks the previewed face
    @Published var search = ""
    @Published var text = ""
    @Published var overrides = UserDefaults.standard.dictionary(forKey: "styles") as? [String: String] ?? [:] {
        didSet { UserDefaults.standard.set(overrides, forKey: "styles") }
    }

    func style(of f: Family) -> Style { overrides[f.id].flatMap(Style.init) ?? f.auto }

    // an override equal to the automatic guess is dropped, so later classifier fixes still apply
    func setStyle(_ s: Style, for f: Family) { overrides[f.id] = s == f.auto ? nil : s.rawValue }

    var preferred: Language? { Language.allCases.first(where: languages.contains) }

    func chooseFonts() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = fontExtensions.compactMap { UTType(filenameExtension: $0) }
        panel.allowsMultipleSelection = true
        panel.prompt = "추가"
        if panel.runModal() == .OK { add(panel.urls) }
    }

    func add(_ urls: [URL]) {
        var forAll: Bool?
        let result = installFonts(urls) { name in
            if let forAll { return forAll }
            let alert = NSAlert()
            alert.messageText = "이미 설치된 서체입니다."
            alert.informativeText = "\(name)\n새로 설치하면 사용자 서체 폴더의 기존 파일은 휴지통으로 이동합니다."
            alert.addButton(withTitle: "건너뛰기")
            alert.addButton(withTitle: "새로 설치")
            alert.showsSuppressionButton = urls.count > 1
            alert.suppressionButton?.title = "남은 서체에도 모두 적용"
            let replace = alert.runModal() == .alertSecondButtonReturn
            if alert.suppressionButton?.state == .on { forAll = replace }
            return replace
        }
        if !result.added.isEmpty { families = loadFamilies() }
        let alert = NSAlert()
        alert.messageText = "추가 \(result.added.count)개 · 건너뜀 \(result.skipped.count)개 · 실패 \(result.failed.count)개"
        alert.informativeText = (result.added + result.skipped.map { "\($0): 건너뜀" } + result.failed).joined(separator: "\n")
        alert.runModal()
    }

    var shown: [Family] {
        families.filter { f in
            let s = style(of: f)
            // families with none of the four languages would only show fallback glyphs (symbols excepted)
            return (!f.languages.isEmpty || s == .symbol)
                && (search.isEmpty || f.id.localizedCaseInsensitiveContains(search))
                && (style == nil || s == style)
                && languages.isSubset(of: f.languages)
                && (trait.map(f.traits.contains) ?? true)
                && f.covers(text)
        }
    }
}

struct ContentView: View {
    @ObservedObject var model: Model
    @State private var selected: Family?
    @State private var listSize = 40.0

    var body: some View {
        ZStack {
            // the list stays alive under the detail page, so its scroll position survives
            HStack(spacing: 0) {
                Sidebar(model: model)
                Rectangle().fill(ink.opacity(0.08)).frame(width: 1)
                list
            }
            .disabled(selected != nil)
            .opacity(selected == nil ? 1 : 0)
            if let family = selected {
                Detail(model: model, family: family,
                       text: model.text.isEmpty ? family.sample(preferred: model.preferred) : model.text,
                       close: { selected = nil })
                    .background(pageColor)
            }
        }
        .dropDestination(for: URL.self) { urls, _ in
            // after the drop returns, so the alert doesn't hold the drag session open
            DispatchQueue.main.async { model.add(urls) }
            return true
        }
    }

    private var list: some View {
        let shown = model.shown
        return VStack(spacing: 0) {
            HStack(spacing: 20) {
                ClearableField(placeholder: "미리보기 문구를 입력하세요", text: $model.text)
                SizeSlider(size: $listSize, range: 14...96)
                Text("\(shown.count)개 패밀리").opacity(0.55)
            }
            .padding(.horizontal, 32).padding(.vertical, 14)
            hairline.frame(height: 1)
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(shown) { f in
                        Row(family: f, preview: f.face(for: model.trait), sample: model.text.isEmpty ? f.sample(preferred: model.preferred) : model.text, size: listSize)
                            .onTapGesture { selected = f }
                            .accessibilityAddTraits(.isButton)
                            .accessibilityAction { selected = f }
                            .contextMenu {
                                ForEach(Style.allCases) { s in
                                    Toggle(s.rawValue, isOn: Binding(get: { model.style(of: f) == s }, set: { _ in model.setStyle(s, for: f) }))
                                }
                            }
                    }
                }
            }
        }
    }
}

struct Sidebar: View {
    @ObservedObject var model: Model

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ClearableField(placeholder: "폰트 검색", text: $model.search, padding: 10)
                .padding(.bottom, 14)
            title("스타일")
            item("All", on: model.style == nil) { model.style = nil }
            ForEach(Style.allCases) { s in item(s.rawValue, on: model.style == s) { model.style = s } }
            title("지원 언어").padding(.top, 14)
            ForEach(Language.allCases) { l in item(l.rawValue, on: model.languages.contains(l)) { model.languages.formSymmetricDifference([l]) } }
            title("굵기 · 너비").padding(.top, 14)
            ForEach(Trait.allCases) { t in item(t.rawValue, on: model.trait == t) { model.trait = model.trait == t ? nil : t } }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.top, 52) // room for the window buttons
        .frame(width: 220, height: 800)
        .background(sideColor)
        .overlay(alignment: .topLeading) {
            if let url = Bundle.main.url(forResource: "foot", withExtension: "svg"), let image = NSImage(contentsOf: url) {
                Image(nsImage: image).renderingMode(.template).resizable().foregroundStyle(footColor).frame(width: 43, height: 41)
                    .offset(x: 159, y: 741)
                    .accessibilityHidden(true)
            }
        }
    }

    private func title(_ s: String) -> some View {
        Text(s).font(ui(14, .bold)).foregroundStyle(ink.opacity(0.5)).padding(.leading, 8).padding(.bottom, 2)
    }

    private func item(_ label: String, on: Bool, action: @escaping () -> Void) -> some View {
        SidebarItem(label: label, on: on, action: action)
    }
}

struct SidebarItem: View {
    let label: String
    let on: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Text(label).font(ui(13, on ? .semibold : .regular))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background(on ? selectedColor : ink.opacity(hovering ? 0.04 : 0), in: RoundedRectangle(cornerRadius: 6))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

struct Row: View {
    let family: Family
    let preview: Face
    let sample: String
    let size: Double
    @State private var hovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(family.id).font(face(family.base, 13)).opacity(0.65)
            Text(sample).font(face(preview, size)).lineLimit(1).fixedSize()
        }
        .padding(.horizontal, 32).padding(.top, 10).padding(.bottom, 8)
        .frame(width: 1059, alignment: .leading)
        .clipped()
        .background(hovering ? rowHover : .clear)
        .overlay(alignment: .bottom) { hairline.frame(height: 1) }
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
    }
}

struct Detail: View {
    @ObservedObject var model: Model
    let family: Family
    @State var text: String
    let close: () -> Void
    @State private var chosen: Face?
    @State private var size = 72.0
    @State private var copied = false

    var body: some View {
        let current = chosen ?? family.face(for: model.trait)
        VStack(spacing: 0) {
            HStack(spacing: 16) {
                Button(action: close) {
                    // the box is part of the label, so all of it takes the click
                    Text("‹ 목록").modifier(Box()).contentShape(Rectangle())
                }
                    .buttonStyle(.plain)
                    .keyboardShortcut(.cancelAction)
                    .padding(.leading, 62) // room for the window buttons
                Text(family.id).font(face(family.base, 18)).lineLimit(1)
                Picker("폰트 분류", selection: Binding(get: { model.style(of: family) }, set: { model.setStyle($0, for: family) })) {
                    ForEach(Style.allCases) { Text($0.rawValue).tag($0) }
                }
                .labelsHidden().fixedSize()
                Spacer()
                Picker("굵기", selection: Binding(get: { current }, set: { chosen = $0 })) {
                    ForEach(family.faces) { Text($0.style).tag($0) }
                }
                .labelsHidden().fixedSize()
                SizeSlider(size: $size, range: 24...160)
                Button {
                    NSPasteboard.general.clearContents()
                    copied = NSPasteboard.general.setString(family.id, forType: .string)
                } label: {
                    Text(copied ? "복사했습니다" : "패밀리 이름 복사")
                        .foregroundStyle(boxColor)
                        .padding(.horizontal, 16).frame(height: 36)
                        .background(ink, in: RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 32).padding(.vertical, 14)
            hairline.frame(height: 1)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(current.style).opacity(0.65)
                        TextField("", text: $text, axis: .vertical)
                            .textFieldStyle(.plain)
                            .font(face(current, size))
                            .accessibilityLabel("미리보기 편집")
                    }
                    .padding(.horizontal, 32).padding(.vertical, 24)
                    .frame(maxWidth: .infinity, minHeight: 230, alignment: .topLeading)
                    .background(boxColor, in: RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(hairline))
                    LazyVStack(spacing: 0) {
                        ForEach(family.faces.filter { $0 != current }) { f in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(f.style).opacity(0.65)
                                Text(text.isEmpty ? family.sample(preferred: model.preferred) : text)
                                    .font(face(f, size / 2)).lineLimit(1).fixedSize()
                            }
                            .padding(.horizontal, 4).padding(.top, 10).padding(.bottom, 8)
                            .frame(width: 1216, alignment: .leading)
                            .clipped()
                            .overlay(alignment: .bottom) { hairline.frame(height: 1) }
                        }
                    }
                    LicenseBox(face: current)
                }
                .padding(32)
            }
        }
    }
}

struct LicenseBox: View {
    let face: Face

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("라이선스").font(ui(14, .bold)).opacity(0.5)
            ForEach(licenseInfo(face.id), id: \.label) { row in
                HStack(alignment: .firstTextBaseline, spacing: 16) {
                    Text(row.label).opacity(0.5).frame(width: 96, alignment: .leading)
                    if let value = row.value, row.label == "링크", let url = webURL(value) {
                        Link(destination: url) { Text(value).underline() }.foregroundStyle(ink)
                    } else {
                        Text(row.value ?? "폰트 파일에 정보 없음")
                            .opacity(row.value == nil ? 0.4 : 1)
                            .textSelection(.enabled)
                    }
                }
            }
            Text("폰트 파일에 담긴 정보입니다. 정확한 사용 조건은 제작사에서 확인해 주세요.")
                .font(ui(8)).opacity(0.4)
        }
        .font(ui(12))
        .padding(.horizontal, 20).padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(boxColor, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(hairline))
    }
}

struct SizeSlider: View {
    @Binding var size: Double
    let range: ClosedRange<Double>

    var body: some View {
        HStack(spacing: 10) {
            Text("크기")
            Slider(value: $size, in: range).frame(width: 130).accessibilityLabel("글자 크기")
            Text("\(Int(size))pt").monospacedDigit().frame(width: 44, alignment: .leading)
        }
    }
}

struct ClearableField: View {
    let placeholder: String
    @Binding var text: String
    var padding: CGFloat = 14

    var body: some View {
        HStack(spacing: 4) {
            TextField(placeholder, text: $text).textFieldStyle(.plain)
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").opacity(0.35)
                        .frame(width: 24, height: 36).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(placeholder) 지우기")
            }
        }
        .modifier(Box(padding: padding))
    }
}

struct Box: ViewModifier {
    var padding: CGFloat = 14
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, padding).frame(height: 36)
            .background(boxColor, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(hairline))
    }
}
