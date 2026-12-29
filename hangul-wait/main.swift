// 한/영 전환(F18) 직후 잠깐(기본 80ms) 친 글자를 붙잡았다가 순서대로 넘긴다.
// macOS 는 전환 신호를 받고 입력기를 바꾸는 데 잠깐 걸려서, 그 사이 친 첫 글자가 이전 언어로 나온다(2026-12-29).
// 키 내용은 저장하지도 보내지도 않는다 — 보는 것은 'F18 인가'뿐이고, 다른 키는 고치지 않고 그대로 돌려준다.
import ApplicationServices
import Carbon
import Foundation

let f18: Int64 = 79
// 기다리는 시간(ms)은 인자로 — 바꿔도 다시 만들 필요가 없다. 키가 멈춘 듯 보이지 않게 300 을 넘기지 않는다
let hold = Double(min(300, max(0, CommandLine.arguments.dropFirst().compactMap { Int($0) }.first ?? 80))) / 1000
var switchedAt = -Double.infinity
var tap: CFMachPort?

func remaining(now: Double, since: Double) -> Double { max(0, min(hold, since + hold - now)) }

if CommandLine.arguments.contains("--selftest") {
    precondition(remaining(now: 10, since: -.infinity) == 0)          // 전환한 적 없음
    precondition(abs(remaining(now: 10.03, since: 10) - (hold - 0.03)) < 1e-9) // 30ms 뒤 → 나머지만
    precondition(remaining(now: 10.5, since: 10) == 0)                // 이미 지남
    precondition(remaining(now: 9, since: 10) == hold)                // 시계가 이상해도 정한 시간을 넘지 않는다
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

let callback: CGEventTapCallBack = { proxy, type, event, _ in
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
    } else if event.getIntegerValueField(.keyboardEventKeycode) == f18 {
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
                        eventsOfInterest: 1 << CGEventType.keyDown.rawValue | 1 << CGEventType.keyUp.rawValue, callback: callback, userInfo: nil)
guard let tap else { print("키 입력을 받을 수 없음"); sleep(5); exit(1) }
CFRunLoopAddSource(CFRunLoopGetCurrent(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
print("시작 — \(Int((hold * 1000).rounded()))ms")
CFRunLoopRun()
