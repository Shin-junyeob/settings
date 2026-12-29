// ⌥숫자로 앱을 앞으로 가져온다. 인자: 1=/Applications/cmux.app 2=…
// F19(NUT65 의 Fn+Insert) = 화면 속 글자 복사, F20(⌃⌥⌘ 를 눌렀다 떼면 hangul-wait 가 보냄) = 단축키 안내 창. 인자 sheet=/경로.html
// 맥에 '이 조합이 눌리면 알려 달라'고 등록하는 방식(RegisterEventHotKey)이라 다른 키 입력은 보지 못한다. 권한은 글자 복사에 쓰는 화면 기록 하나.
import AppKit
import Carbon
import ScreenCaptureKit
import Vision
import WebKit

let codes = ["1": kVK_ANSI_1, "2": kVK_ANSI_2, "3": kVK_ANSI_3, "4": kVK_ANSI_4, "5": kVK_ANSI_5,
             "6": kVK_ANSI_6, "7": kVK_ANSI_7, "8": kVK_ANSI_8, "9": kVK_ANSI_9]
func parse(_ a: String) -> (Int, URL)? {
    let p = a.split(separator: "=", maxSplits: 1).map(String.init)
    guard p.count == 2, let c = codes[p[0]], p[1].hasPrefix("/") else { return nil }
    return (c, URL(fileURLWithPath: p[1]))
}
// 그림 속 글자(한국어·영어)를 위에서 아래로. 맥 안에서만 읽는다
func readText(_ img: CGImage) -> String {
    let q = VNRecognizeTextRequest()
    q.recognitionLevel = .accurate; q.recognitionLanguages = ["ko-KR", "en-US"]; q.usesLanguageCorrection = true
    let t = Date()
    do { try VNImageRequestHandler(cgImage: img).perform([q]) } catch { print("글자 읽기 실패: \(error)") }
    if Date().timeIntervalSince(t) > 3 { print("글자 읽기 \(Int(Date().timeIntervalSince(t)))초") }
    return (q.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
}
let sample = "안녕하세요 단축키\nHello 2026"
func sampleImage() -> NSImage {
    NSImage(size: NSSize(width: 700, height: 160), flipped: true) { r in
        NSColor.white.setFill(); r.fill()
        for (i, t) in sample.split(separator: "\n").enumerated() {
            (String(t) as NSString).draw(at: NSPoint(x: 20, y: 20 + 70 * i), withAttributes: [.font: NSFont.systemFont(ofSize: 40), .foregroundColor: NSColor.black]) }
        return true }
}
func readSample() -> String { readText(sampleImage().cgImage(forProposedRect: nil, context: nil, hints: nil)!) }
if CommandLine.arguments.contains("--selftest") {
    let got = readSample()
    precondition(got == sample, got)
    precondition(parse("2=/A b.app")! == (kVK_ANSI_2, URL(fileURLWithPath: "/A b.app")))
    precondition(parse("x=/A.app") == nil && parse("1") == nil && parse("1=A.app") == nil)
    print("app-keys selftest ok"); exit(0)
}
// 화면의 한 곳을 찍는다(왼쪽 위 기준). screencapture 도구를 불러 쓰면 이 앱의 권한이 닿지 않아 바탕화면만 찍혔다(실측)
func shoot(_ r: CGRect, _ done: @escaping (CGImage?) -> Void) {
    SCScreenshotManager.captureImage(in: r) { img, e in
        if let e { print("찍지 못함: \(e.localizedDescription)") }
        DispatchQueue.main.async { done(img) }
    }
}
// 진단: 지금 화면을 찍어 몇 글자를 읽는지만 센다(내용은 적지 않고, 창도 띄우지 않는다)
if CommandLine.arguments.contains("--shot-test") {
    shoot(CGDisplayBounds(CGMainDisplayID())) { img in
        print("그림 \(img.map { "\($0.width)x\($0.height)" } ?? "없음") · 글자 \(img.map(readText)?.count ?? 0)자"); print("끝"); exit(0)
    }
    RunLoop.main.run()
}
var actions: [() -> Void] = []

func show(_ url: URL) {
    let id = Bundle(url: url)?.bundleIdentifier
    if id != nil && NSWorkspace.shared.frontmostApplication?.bundleIdentifier == id { return }  // 이미 보고 있으면 그대로
    let c = NSWorkspace.OpenConfiguration(); c.activates = true
    NSWorkspace.shared.openApplication(at: url, configuration: c) { _, e in if let e { print("열지 못함 \(url.path): \(e.localizedDescription)") } }
}

// 영역을 드래그하면 그 안의 글자를 클립보드로. 그림은 메모리에서만 쓰고 저장하지 않는다
final class Picker: NSView {
    var start: NSPoint?, box = NSRect.zero, done: (NSRect?) -> Void = { _ in }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .crosshair) }
    override func draw(_ r: NSRect) {
        NSColor.black.withAlphaComponent(0.25).setFill(); bounds.fill()
        if box.width > 0 { NSColor.clear.setFill(); box.fill(using: .copy); NSColor.white.setStroke(); NSBezierPath(rect: box).stroke() }
    }
    override func mouseDown(with e: NSEvent) { start = convert(e.locationInWindow, from: nil) }
    override func mouseDragged(with e: NSEvent) {
        guard let a = start else { return }
        let b = convert(e.locationInWindow, from: nil)
        box = NSRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(a.x - b.x), height: abs(a.y - b.y)); needsDisplay = true
    }
    override func mouseUp(with e: NSEvent) { done(box.width > 4 && box.height > 4 ? box : nil) }
}
var pickers: [Sheet] = []
func grabText() {
    if !pickers.isEmpty { endPick(); return }
    guard CGPreflightScreenCaptureAccess() else {  // 도는 중에 켠 권한은 알아채지 못해서, 끝내면 launchd 가 다시 띄운다
        print("화면 기록 권한이 없음"); CGRequestScreenCaptureAccess(); NSSound.beep()
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { exit(1) }; return
    }
    for sc in NSScreen.screens {
        let w = Sheet(contentRect: sc.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        w.level = .screenSaver; w.isOpaque = false; w.backgroundColor = .clear; w.isReleasedWhenClosed = false
        w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]; w.onCancel = endPick
        let v = Picker(frame: NSRect(origin: .zero, size: sc.frame.size)); w.contentView = v
        v.done = { box in
            endPick()
            guard let box else { return }
            let top = NSScreen.screens[0].frame.maxY
            let r = CGRect(x: sc.frame.minX + box.minX, y: top - (sc.frame.minY + box.maxY), width: box.width, height: box.height)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { shoot(r, copyText) }  // 어두운 막이 사라진 뒤에 찍는다
        }
        w.setFrame(sc.frame, display: true); w.makeKeyAndOrderFront(nil); w.makeFirstResponder(v); pickers.append(w)
    }
}
func endPick() { pickers.forEach { $0.orderOut(nil) }; pickers = [] }
func copyText(_ img: CGImage?) {
    guard let img else { NSSound(named: "Basso")?.play(); return }
    DispatchQueue.global(qos: .userInitiated).async {
        let text = readText(img)
        DispatchQueue.main.async {
            print("글자 복사: \(text.count)자")  // 내용은 적지 않는다
            if text.isEmpty { NSSound(named: "Basso")?.play(); return }
            NSPasteboard.general.clearContents(); NSPasteboard.general.setString(text, forType: .string)
            NSSound(named: "Glass")?.play()
        }
    }
}

// 단축키 안내 창 — 같은 키를 다시 누르거나 Esc, 다른 앱을 누르면 닫힌다
final class Sheet: NSPanel {
    override var canBecomeKey: Bool { true }
    var onCancel: (() -> Void)?
    override func cancelOperation(_ sender: Any?) { if let c = onCancel { c() } else { orderOut(nil) } }
}
var sheet: Sheet?
func toggleSheet(_ url: URL) {
    if let s = sheet, s.isVisible { s.orderOut(nil); return }
    let s = sheet ?? {
        let s = Sheet(contentRect: NSRect(x: 0, y: 0, width: 1300, height: 760), styleMask: [.titled, .closable, .resizable, .fullSizeContentView, .nonactivatingPanel], backing: .buffered, defer: false)
        s.title = "단축키"; s.titlebarAppearsTransparent = true; s.titleVisibility = .hidden
        s.level = .floating; s.isReleasedWhenClosed = false; s.hidesOnDeactivate = false
        s.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        s.contentView = WKWebView(frame: .zero)
        NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: s, queue: .main) { _ in s.orderOut(nil) }
        sheet = s; return s
    }()
    (s.contentView as? WKWebView)?.loadFileURL(url, allowingReadAccessTo: url)  // 고친 내용이 바로 보이게 매번 새로 읽는다
    if let v = NSScreen.main?.visibleFrame { s.setContentSize(NSSize(width: min(1300, v.width - 40), height: min(760, v.height - 40))) }
    s.center(); s.makeKeyAndOrderFront(nil)
}

setvbuf(stdout, nil, _IOLBF, 0)
NSApplication.shared.setActivationPolicy(.accessory)
var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
    var k = EventHotKeyID()
    GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &k)
    if Int(k.id) < actions.count { actions[Int(k.id)]() }
    return noErr
}, 1, &spec, nil, nil)
func register(_ code: Int, _ mods: Int, _ name: String, _ act: @escaping () -> Void) {
    var ref: EventHotKeyRef?
    let s = RegisterEventHotKey(UInt32(code), UInt32(mods), EventHotKeyID(signature: 0x41504B59, id: UInt32(actions.count)), GetApplicationEventTarget(), 0, &ref)
    actions.append(act)
    print(s == noErr ? "등록 \(name)" : "등록 실패(\(s)) \(name)")
}
register(kVK_F19, 0, "F19 글자 복사", grabText)
for a in CommandLine.arguments.dropFirst() {
    if a.hasPrefix("sheet=/") { let u = URL(fileURLWithPath: String(a.dropFirst(6))); register(kVK_F20, 0, "F20 안내", { toggleSheet(u) }) }
    else if let (code, url) = parse(a) { register(code, optionKey, "⌥\(a)", { show(url) }) }
    else { print("잘못된 인자: \(a)") }
}
print("화면 기록 권한 \(CGPreflightScreenCaptureAccess() ? "있음" : "없음")")
DispatchQueue.global(qos: .utility).async { _ = readSample(); print("글자 읽기 준비됨") }  // 설치 뒤 첫 인식은 15초쯤 걸려서 미리 해 둔다
NSApplication.shared.run()
