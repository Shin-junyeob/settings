#!/usr/bin/env bash
# ⌥숫자 앱 바로 가기를 만들어 로그인 때 자동으로 뜨게 한다. 앱을 바꾸려면 아래 APPS 를 고치고 다시 실행. 지우기: ./install.sh --remove
set -euo pipefail
cd "$(dirname "$0")"
APPS=("1=/Applications/cmux.app" "2=/Applications/Safari.app" "3=/Applications/KakaoTalk.app")
SHEET="$HOME/Developer/docs/keyboard/nut65-shortcuts.html"   # ⌃⌥⌘ 로 띄우는 안내
APP="$HOME/Applications/AppKeys.app"; P="$HOME/Library/LaunchAgents/local.app-keys.plist"; G="gui/$(id -u)"
launchctl bootout "$G/local.app-keys" 2>/dev/null && sleep 1 || true
if [ "${1:-}" = --remove ]; then rm -rf "$APP" "$P"; echo "지웠습니다"; exit; fi
for a in "${APPS[@]}"; do [ -d "${a#*=}" ] || { echo "앱이 없음: ${a#*=}" >&2; exit 1; }; done
mkdir -p "$APP/Contents/MacOS" "$(dirname "$P")"
swiftc -O main.swift -o "$APP/Contents/MacOS/AppKeys"
"$APP/Contents/MacOS/AppKeys" --selftest
cat > "$APP/Contents/Info.plist" <<X
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>CFBundleIdentifier</key><string>local.app-keys</string><key>CFBundleName</key><string>AppKeys</string>
<key>CFBundleExecutable</key><string>AppKeys</string><key>CFBundlePackageType</key><string>APPL</string><key>LSUIElement</key><true/></dict></plist>
X
# 개발자 인증서로 서명하면 다시 만들어도 화면 기록 권한이 유지된다
ID="$(security find-identity -v -p codesigning | awk '/Apple Development/{print $2; exit}')"
codesign --force --options runtime -s "${ID:--}" "$APP" 2>/dev/null
{ cat <<X
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>Label</key><string>local.app-keys</string><key>ProgramArguments</key><array><string>$APP/Contents/MacOS/AppKeys</string>
X
for a in "${APPS[@]}" "sheet=$SHEET"; do echo "<string>$a</string>"; done
echo "</array><key>RunAtLoad</key><true/><key>KeepAlive</key><true/><key>ProcessType</key><string>Interactive</string><key>StandardOutPath</key><string>$HOME/Library/Logs/app-keys.log</string></dict></plist>"; } > "$P"
launchctl bootstrap "$G" "$P"; echo "설치했습니다"
