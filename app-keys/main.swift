// ⌥숫자로 앱을 앞으로 가져온다. 인자: 1=/Applications/cmux.app 2=…
// 맥에 '이 조합이 눌리면 알려 달라'고 등록하는 방식(RegisterEventHotKey)이라 다른 키 입력은 보지 못하고, 권한도 필요 없다.
import AppKit
import Carbon

let codes = ["1": kVK_ANSI_1, "2": kVK_ANSI_2, "3": kVK_ANSI_3, "4": kVK_ANSI_4, "5": kVK_ANSI_5,
             "6": kVK_ANSI_6, "7": kVK_ANSI_7, "8": kVK_ANSI_8, "9": kVK_ANSI_9]
func parse(_ a: String) -> (Int, URL)? {
    let p = a.split(separator: "=", maxSplits: 1).map(String.init)
    guard p.count == 2, let c = codes[p[0]], p[1].hasPrefix("/") else { return nil }
    return (c, URL(fileURLWithPath: p[1]))
}
if CommandLine.arguments.contains("--selftest") {
    precondition(parse("2=/A b.app")! == (kVK_ANSI_2, URL(fileURLWithPath: "/A b.app")))
    precondition(parse("x=/A.app") == nil && parse("1") == nil && parse("1=A.app") == nil)
    print("app-keys selftest ok"); exit(0)
}
var apps: [URL] = []

func show(_ url: URL) {
    let id = Bundle(url: url)?.bundleIdentifier
    if id != nil && NSWorkspace.shared.frontmostApplication?.bundleIdentifier == id { return }  // 이미 보고 있으면 그대로
    let c = NSWorkspace.OpenConfiguration(); c.activates = true
    NSWorkspace.shared.openApplication(at: url, configuration: c) { _, e in if let e { print("열지 못함 \(url.path): \(e.localizedDescription)") } }
}

setvbuf(stdout, nil, _IOLBF, 0)
NSApplication.shared.setActivationPolicy(.accessory)
var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
    var k = EventHotKeyID()
    GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &k)
    if Int(k.id) < apps.count { show(apps[Int(k.id)]) }
    return noErr
}, 1, &spec, nil, nil)
for a in CommandLine.arguments.dropFirst() {
    guard let (code, url) = parse(a) else { print("잘못된 인자: \(a)"); continue }
    var ref: EventHotKeyRef?
    let s = RegisterEventHotKey(UInt32(code), UInt32(optionKey), EventHotKeyID(signature: 0x41504B59, id: UInt32(apps.count)), GetApplicationEventTarget(), 0, &ref)
    apps.append(url)
    print(s == noErr ? "등록 ⌥\(a)" : "등록 실패(\(s)) ⌥\(a)")
}
NSApplication.shared.run()
