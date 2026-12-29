#!/usr/bin/env bash
# hangul-wait 를 만들어 로그인 때 자동으로 뜨게 한다.
#   ./install.sh [ms]      만들고 설치(기다리는 시간, 기본 80)
#   ./install.sh --remove  끄고 지우기
set -euo pipefail
cd "$(dirname "$0")"
APP="$HOME/Applications/HangulWait.app"; LA="$HOME/Library/LaunchAgents"; G="gui/$(id -u)"
off() { launchctl bootout "$G/$1" 2>/dev/null || true; rm -f "$LA/$1.plist"; }
off local.aula-capslock   # 예전 이름
if [ "${1:-}" = --remove ]; then
  off local.hangul-wait; off local.capslock-f18; rm -rf "$APP"
  for m in '{"VendorID":0x258a,"ProductID":0x10c}' '{"Product":"Apple Internal Keyboard / Trackpad"}'; do
    hidutil property --matching "$m" --set '{"UserKeyMapping":[]}' >/dev/null; done
  echo "지웠습니다"; exit
fi
MS="${1:-80}"; [[ "$MS" =~ ^[0-9]+$ ]] || { echo "ms 는 숫자로" >&2; exit 2; }
mkdir -p "$APP/Contents/MacOS" "$LA"
swiftc -O main.swift -o "$APP/Contents/MacOS/HangulWait"
"$APP/Contents/MacOS/HangulWait" --selftest
cat > "$APP/Contents/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>CFBundleIdentifier</key><string>local.hangul-wait</string><key>CFBundleName</key><string>HangulWait</string>
<key>CFBundleExecutable</key><string>HangulWait</string><key>CFBundlePackageType</key><string>APPL</string><key>LSUIElement</key><true/></dict></plist>
P
# 개발자 인증서로 서명하면 다시 만들어도 손쉬운 사용 권한이 유지된다. 없으면 임시 서명(다시 만들 때마다 권한을 새로 켜야 함)
ID="$(security find-identity -v -p codesigning | awk '/Apple Development/{print $2; exit}')"
# runtime: 다른 프로그램이 DYLD_INSERT_LIBRARIES 로 코드를 끼워 넣어 이 앱의 권한을 빌려 쓰지 못하게 한다
codesign --force --options runtime -s "${ID:--}" "$APP" 2>/dev/null
cat > "$LA/local.hangul-wait.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>Label</key><string>local.hangul-wait</string>
<key>ProgramArguments</key><array><string>$APP/Contents/MacOS/HangulWait</string><string>$MS</string></array>
<key>RunAtLoad</key><true/><key>KeepAlive</key><true/><key>ProcessType</key><string>Interactive</string>
<key>StandardOutPath</key><string>$HOME/Library/Logs/hangul-wait.log</string></dict></plist>
P
# Caps Lock → F18: AULA F87 Pro(유선)와 맥북 키보드. 다시 꽂으면 풀려서 20초마다. NUT65 는 키보드 안에서 바꿨다
MAP='{"UserKeyMapping":[{"HIDKeyboardModifierMappingSrc":0x700000039,"HIDKeyboardModifierMappingDst":0x70000006D}]}'
cat > "$LA/local.capslock-f18.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>Label</key><string>local.capslock-f18</string>
<key>ProgramArguments</key><array><string>/bin/sh</string><string>-c</string>
<string>hidutil property --matching '{"VendorID":0x258a,"ProductID":0x10c}' --set '$MAP'; hidutil property --matching '{"Product":"Apple Internal Keyboard / Trackpad"}' --set '$MAP'</string></array>
<key>RunAtLoad</key><true/><key>StartInterval</key><integer>20</integer>
<key>StandardOutPath</key><string>/dev/null</string><key>StandardErrorPath</key><string>/dev/null</string></dict></plist>
P
for j in local.hangul-wait local.capslock-f18; do
  launchctl bootout "$G/$j" 2>/dev/null && sleep 1 || true; launchctl bootstrap "$G" "$LA/$j.plist"; done
echo "설치했습니다 — 처음이거나 다시 만들었으면 시스템 설정 → 개인정보 보호 및 보안 → 손쉬운 사용에서 HangulWait 를 켜세요"
