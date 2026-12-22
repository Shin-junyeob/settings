#!/usr/bin/env bash
# cmux 레이아웃의 ③ 패널에서 도는 mods 허브 자리. 허브를 띄우고, 닫히면 /mods 신호를 기다렸다가 다시 띄운다.
# 인자 feed 를 주면 ② 패널의 세션 활동(feed.py) 자리 — 같은 /mods 신호에 함께 다시 뜬다(2026-12-22 사용자).
#
# /mods 는 cmux 를 직접 건드리지 않고 신호 파일만 만든다. 백그라운드 세션은 Claude 데몬의 환경을 물려받는데,
# cmux(socketControlMode=cmuxOnly)는 그 데몬이 시작된 탭이 닫히면 데몬 아래 세션 전부를 'cmux 밖'으로 보고
# 소켓 접근을 막는다(2026-10-19 실측). 그래서 cmux 일은 cmux 안에서 도는 이 스크립트가 한다.
# 허브는 ① 패널에 열린 세션을 따라간다(--follow-pane cmux:0 = 이 워크스페이스의 0번 패널).
BIN="$HOME/Developer/personal/working_place/pane-tools/bin"
SLOT="${1:-mods}"
case "$SLOT" in
  mods) WHAT="허브" TITLE="mods 허브" ZD="$HOME/.claude/pane-tools/slot-zsh" ;;
  feed) WHAT="세션 활동" TITLE="세션 활동" ZD="$HOME/.claude/pane-tools/slot-zsh-feed" ;;
  *) echo "사용법: $0 [mods|feed]" >&2; exit 2 ;;
esac
SIG="$HOME/.claude/pane-tools/mods-slot.signal"
# 이 자리가 원인 모르게 두 번 꺼졌다(2026-10-20·21, ③ 에 셸만 남음) — 다음엔 왜인지 보이게 시작·허브 종료·끝난 이유를 적는다
LOG="$HOME/Library/Logs/cmux-$SLOT-pane.log"
log() { echo "$(date '+%F %T') [$$] $*" >> "$LOG"; }
# Ctrl+C 한 번에 이 자리가 꺼져 /mods 가 안 먹었다(2026-10-28 00:07·00:13 — 닫힌 화면의 안내 문구를 보고 누름).
# 실수로 눌러도 버티게 한 번은 무시하고 적어 두며, 3초 안에 두 번 눌러야 끝낸다
on_int() {
  local now; now=$(date +%s)
  if (( now - ${LAST_INT:-0} <= 3 )); then log "끝남 — Ctrl+C 두 번"; exit 130; fi
  LAST_INT=$now
  log "Ctrl+C 한 번 — 무시(3초 안에 한 번 더 누르면 끝)"
}
trap on_int INT
trap 'log "끝남 — 신호 TERM/HUP"; exit 143' TERM HUP
trap 'log "종료 (exit $?)"' EXIT
log "시작"
mkdir -p "$(dirname "$SIG")"
# 허브를 닫으면 이 칸은 평소 터미널(zsh)로 쓴다 — 빈 화면으로 /mods 만 기다리면 칸 하나가 놀았다(2026-10-28).
# 그 zsh 는 평소 설정을 그대로 읽고, USR1 을 받으면 끝난다 → 아래 반복이 허브를 다시 띄운다. 명령이 도는 중이면
# zsh 가 그 명령이 끝난 뒤 처리한다(실행 중인 걸 끊지 않는다).
ZPID="$ZD/pid"
CLOSED="$ZD/closed"  # feed 가 닫힌 시각 — 이보다 새 신호만 본다
mkdir -p "$ZD"
cat > "$ZD/.zshenv" <<EOF
ZDOTDIR="\$HOME"; [ -f "\$HOME/.zshenv" ] && source "\$HOME/.zshenv"; ZDOTDIR="$ZD"
EOF
cat > "$ZD/.zshrc" <<EOF
ZDOTDIR="\$HOME"; [ -f "\$HOME/.zshrc" ] && source "\$HOME/.zshrc"
echo \$\$ > "$ZPID"
TRAPUSR1() { exit 0 }
EOF
run() {
  if [ "$SLOT" = feed ]; then
    ( trap '' INT; exec python3 "$BIN/feed.py" )  # Ctrl+C 로는 안 닫힌다(허브와 같게) — 닫기는 q
  else
    python3 "$BIN/hub.py" --follow-pane cmux:0
  fi
}
# 신호 파일은 ③ 이 만들고 지우는 주인 — feed 는 지우지 않고, 닫힌 뒤에 새로 찍힌 것인지만 본다
signaled() { if [ "$SLOT" = feed ]; then [ "$SIG" -nt "$CLOSED" ]; else [ -e "$SIG" ]; fi; }
while :; do
  run
  log "$WHAT 종료 (exit $?)"
  # 떠 있는 동안 들어온 /mods 는 버린다 — 안 그러면 닫자마자 다시 열린다
  if [ "$SLOT" = feed ]; then touch "$CLOSED"; else rm -f "$SIG"; fi
  rm -f "$ZPID"
  clear
  # Ctrl+C 는 안내하지 않는다 — '(Ctrl+C: 이 자리 끝내기)'를 해야 할 일로 읽고 눌러서 이 자리가 꺼졌다(2026-10-28)
  echo "$TITLE 화면을 닫았습니다 — 이 칸은 터미널로 쓰고, Claude 에서 /mods 를 입력하면 다시 뜹니다."
  ( until signaled; do sleep 1; done
    until [ -s "$ZPID" ]; do sleep 0.2; done
    kill -USR1 "$(cat "$ZPID")" ) &
  WATCH=$!
  ZDOTDIR="$ZD" zsh -i
  kill "$WATCH" 2>/dev/null
  wait "$WATCH" 2>/dev/null
done
