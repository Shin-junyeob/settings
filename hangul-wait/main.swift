// 한/영 전환(F18) 직후 잠깐(기본 80ms) 친 글자를 붙잡았다가 순서대로 넘긴다.
// macOS 는 전환 신호를 받고 입력기를 바꾸는 데 잠깐 걸려서, 그 사이 친 첫 글자가 이전 언어로 나온다(2026-12-29).
// 키 내용은 저장하지도 보내지도 않는다 — 보는 것은 'F18 인가'뿐이고, 다른 키는 고치지 않고 그대로 돌려준다(창 정렬 ⌥←→↑ 는 가로챈다).
import AppKit
import ApplicationServices
import Carbon
import Foundation

let f18: Int64 = 79
// 기다리는 시간(ms)은 인자로 — 바꿔도 다시 만들 필요가 없다. 키가 멈춘 듯 보이지 않게 300 을 넘기지 않는다
let hold = Double(min(300, max(0, CommandLine.arguments.dropFirst().compactMap { Int($0) }.first ?? 80))) / 1000
var switchedAt = -Double.infinity
var tap: CFMachPort?
// ⌃⌥⌘ 만 함께 눌렀다가 다른 키 없이 떼면 F20 을 보낸다(app-keys 가 받아 단축키 안내를 띄운다)
let chord: CGEventFlags = [.maskControl, .maskAlternate, .maskCommand]
struct Chord {
    var armed = false
    mutating func flags(_ f: CGEventFlags) -> Bool {
        let now = f.intersection([.maskControl, .maskAlternate, .maskCommand, .maskShift])
        if now == chord { armed = true; return false }
        let fire = armed && now.isSubset(of: chord)
        armed = false
        return fire
    }
}
var three = Chord()

func remaining(now: Double, since: Double) -> Double { max(0, min(hold, since + hold - now)) }

if CommandLine.arguments.contains("--selftest") {
    precondition(remaining(now: 10, since: -.infinity) == 0)          // 전환한 적 없음
    precondition(abs(remaining(now: 10.03, since: 10) - (hold - 0.03)) < 1e-9) // 30ms 뒤 → 나머지만
    precondition(remaining(now: 10.5, since: 10) == 0)                // 이미 지남
    precondition(remaining(now: 9, since: 10) == hold)                // 시계가 이상해도 정한 시간을 넘지 않는다
    var c = Chord()
    precondition(!c.flags(.maskControl) && !c.flags(chord) && c.flags(.maskCommand) && !c.flags([]))  // 셋 → 떼면 한 번만
    precondition(!c.flags(chord)); c.armed = false; precondition(!c.flags([]))                          // 사이에 다른 키
    precondition(!c.flags(chord) && !c.flags([chord, .maskShift]) && !c.flags([]))                       // Shift 까지 누름
    print("hangul-wait selftest ok"); exit(0)
}

// 진단: F18 을 300ms 동안 누르고 있을 때 맥이 언제 전환하는지 잰다(누를 때인지 뗄 때인지). 짝수 번이라 원래 언어로 돌아온다
if CommandLine.arguments.contains("--probe") {
    setvbuf(stdout, nil, _IOLBF, 0)
    func source() -> String {
        let s = TISCopyCurrentKeyboardInputSource().takeRetainedValue()
        return Unmanaged<CFString>.fromOpaque(TISGetInputSourceProperty(s, kTISPropertyInputSourceID)!).takeUnretainedValue() as String
    }
    func f18Event(_ down: Bool) { CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(f18), keyDown: down)?.post(tap: .cghidEventTap) }
    print("probe 권한 \(AXIsProcessTrusted())")
    for _ in 0..<4 {
        let before = source(), t0 = ProcessInfo.processInfo.systemUptime
        var up = false, changed = -1.0
        f18Event(true)
        while true {
            CFRunLoopRunInMode(.defaultMode, 0.002, false)
            let t = ProcessInfo.processInfo.systemUptime - t0
            if !up && t >= 0.3 { f18Event(false); up = true }
            if changed < 0 && source() != before { changed = t }
            if t > 0.9 { break }
        }
        print(changed < 0 ? "전환 안 됨" : "누른 뒤 \(Int(changed * 1000))ms 에 전환 (300ms 에 뗌)")
    }
    exit(0)
}

// ── 창 정렬: ⌥← 왼쪽 절반 · ⌥→ 오른쪽 절반 · ⌥↑ 꽉 채우기. 맥 기본 정렬 단축키는 안 되는 앱이 있어서 창을 직접 옮긴다
enum Place: Int64, CaseIterable { case left = 123, right = 124, fill = 126 }
func target(_ p: Place, in v: CGRect) -> CGRect {
    switch p {
    case .left: return CGRect(x: v.minX, y: v.minY, width: (v.width / 2).rounded(.down), height: v.height)
    case .right: let w = (v.width / 2).rounded(.down); return CGRect(x: v.maxX - w, y: v.minY, width: w, height: v.height)
    case .fill: return v
    }
}
func axFrame(_ w: AXUIElement) -> CGRect? {
    var p: CFTypeRef?, s: CFTypeRef?, o = CGPoint.zero, z = CGSize.zero
    guard AXUIElementCopyAttributeValue(w, kAXPositionAttribute as CFString, &p) == .success, AXUIElementCopyAttributeValue(w, kAXSizeAttribute as CFString, &s) == .success,
          AXValueGetValue(p as! AXValue, .cgPoint, &o), AXValueGetValue(s as! AXValue, .cgSize, &z) else { return nil }
    return CGRect(origin: o, size: z)
}
func setFrame(_ w: AXUIElement, _ f: CGRect) {
    var o = f.origin, z = f.size
    let po = AXValueCreate(.cgPoint, &o)!, si = AXValueCreate(.cgSize, &z)!
    AXUIElementSetAttributeValue(w, kAXSizeAttribute as CFString, si)      // 먼저 줄여야 화면 밖으로 밀리지 않는다
    AXUIElementSetAttributeValue(w, kAXPositionAttribute as CFString, po)
    AXUIElementSetAttributeValue(w, kAXSizeAttribute as CFString, si)
}
func focusedWindow(_ pid: pid_t) -> AXUIElement? {
    let app = AXUIElementCreateApplication(pid); AXUIElementSetMessagingTimeout(app, 1)
    var w: CFTypeRef?
    for a in [kAXFocusedWindowAttribute, kAXMainWindowAttribute] where AXUIElementCopyAttributeValue(app, a as CFString, &w) == .success { return (w as! AXUIElement) }
    return nil
}
func visible(for f: CGRect) -> CGRect {  // 창이 있는 화면에서 메뉴 막대·Dock 을 뺀 자리(왼쪽 위 기준)
    let top = NSScreen.screens[0].frame.maxY
    let all = NSScreen.screens.map { s in CGRect(x: s.visibleFrame.minX, y: top - s.visibleFrame.maxY, width: s.visibleFrame.width, height: s.visibleFrame.height) }
    func area(_ r: CGRect) -> CGFloat { let i = r.intersection(f); return i.isNull ? 0 : i.width * i.height }
    return all.max { area($0) < area($1) }!
}
func place(_ p: Place, pid: pid_t) {
    guard let w = focusedWindow(pid), let f = axFrame(w) else { return }
    var full: CFTypeRef?
    if AXUIElementCopyAttributeValue(w, "AXFullScreen" as CFString, &full) == .success, (full as? Bool) == true { return }  // 전체 화면은 그대로
    setFrame(w, target(p, in: visible(for: f)))
}
// 진단: 그 앱의 창을 세 자리로 옮겨 보고 제자리로 돌린다
if let i = CommandLine.arguments.firstIndex(of: "--place-test"), let pid = CommandLine.arguments.dropFirst(i + 1).first.flatMap({ pid_t($0) }) {
    guard let w = focusedWindow(pid), let f = axFrame(w) else { print("창을 못 찾음"); exit(1) }
    for p in Place.allCases {
        let want = target(p, in: visible(for: f)); place(p, pid: pid); usleep(250_000)
        let got = axFrame(w) ?? .zero
        print("\(p) \(abs(got.minX - want.minX) < 3 && abs(got.width - want.width) < 3 && abs(got.height - want.height) < 30 ? "됨" : "다름") 원함 \(want) 실제 \(got)")
    }
    setFrame(w, f); exit(0)
}

let callback: CGEventTapCallBack = { proxy, type, event, _ in
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
    } else if type == .flagsChanged {
        if three.flags(event.flags) {
            for down in [true, false] {
                if let e = CGEvent(keyboardEventSource: nil, virtualKey: 90, keyDown: down) { e.flags = []; e.tapPostEvent(proxy) }
            }
        }
        return Unmanaged.passUnretained(event)
    }
    if type == .keyDown { three.armed = false }
    if let p = Place(rawValue: event.getIntegerValueField(.keyboardEventKeycode)),
       event.flags.intersection([.maskControl, .maskAlternate, .maskCommand, .maskShift]) == .maskAlternate {
        if type == .keyDown, event.getIntegerValueField(.keyboardEventAutorepeat) == 0 {
            DispatchQueue.main.async { if let a = NSWorkspace.shared.frontmostApplication { place(p, pid: a.processIdentifier) } }  // 키 처리를 붙잡지 않게 뒤로
        }
        return nil
    }
    if event.getIntegerValueField(.keyboardEventKeycode) == f18 {
        // macOS 는 F18 을 '뗄 때' 전환한다(실측: 떼고 14~44ms 뒤). 떼기 전에 친 글자가 이전 언어로 나오니,
        // 누르는 순간 '누름+뗌'을 함께 보내고 진짜 뗌·반복은 버린다
        if type == .keyDown, event.getIntegerValueField(.keyboardEventAutorepeat) == 0, let up = event.copy() {
            up.type = .keyUp
            event.tapPostEvent(proxy); up.tapPostEvent(proxy)
            switchedAt = ProcessInfo.processInfo.systemUptime
        }
        return nil
    } else if type == .keyDown {
        let wait = remaining(now: ProcessInfo.processInfo.systemUptime, since: switchedAt)
        if wait > 0 { usleep(useconds_t(wait * 1_000_000)) }  // 여기서 쉬는 동안 뒤 글자들은 순서대로 기다린다
    }
    return Unmanaged.passUnretained(event)
}

setvbuf(stdout, nil, _IOLBF, 0)
if !AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary) {
    print("손쉬운 사용 권한을 기다리는 중")
    sleep(30); exit(1)  // 도는 동안 켠 권한은 알아채지 못한다(실측) — 끝내면 launchd 가 다시 띄워 새로 확인한다
}
tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                        eventsOfInterest: 1 << CGEventType.keyDown.rawValue | 1 << CGEventType.keyUp.rawValue | 1 << CGEventType.flagsChanged.rawValue, callback: callback, userInfo: nil)
guard let tap else { print("키 입력을 받을 수 없음"); sleep(5); exit(1) }
CFRunLoopAddSource(CFRunLoopGetCurrent(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
print("시작 — \(Int((hold * 1000).rounded()))ms")
NSApplication.shared.setActivationPolicy(.accessory)
NSApplication.shared.run()  // CFRunLoopRun 이면 화면 크기·Dock 변화를 모른다
