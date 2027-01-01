<!-- 지도: 이 저장소가 `~/.claude`의 실체(심링크) — 고치면 바로 모든 세션에 반영된다 | 공개 저장소: 비밀값·이 맥 전용 값(peon-ping 등)은 올리지 않는다 | 새 에이전트는 `install.sh`에 추가하고, 실제 요청으로 불리는지 `claude -p`로 잰다 | cmux ③ 허브 자리와 `/mods` 신호 파일 방식은 바꾸지 않는다 -->
# settings — Claude 환경 단일 저장소

Claude Code와 관련된 모든 것의 실체를 여기 두고, 전역 경로(`~/.claude/`)에서는
**심볼릭 링크로 접근**한다. 파일 실체가 하나뿐이므로 "저장소 내용 = 실제 동작 중인 설정"이
항상 일치한다.

## 사용법

```sh
./install.sh          # 링크 생성/복구 (새 맥북 세팅 시에도 이것만 실행)
./install.sh --check  # 링크 상태 점검, 변경 없음
harness-tree          # 지금 하네스 구조를 트리로 출력 (어느 폴더에서나)
harness-tree --html   # 같은 구조를 HTML 지도로(~/.cache/harness-map/, 브라우저로 열림) — CLAUDE.md마다 한 페이지,
                      # 로컬 .claude·물려받는 것·매 세션 읽히는 글자 수·여러 층에 같은 문장 경고 (harness_map.py, --selftest)
```

## 구조

| 경로 | 심링크 | 역할 |
|------|--------|------|
| `claude/` | **O** → `~/.claude/` | 전역에서 동작해야 하는 실체 파일 |
| `harness-tree.sh` | **O** → `~/.local/bin/harness-tree` | 현재 구조를 실제 파일시스템에서 읽어 출력 |
| `cmux-mods-pane.sh` | X (cmux 레이아웃 ③·②가 직접 실행) | mods 허브(③)·세션 활동(② — 인자 `feed`) 자리 지킴이 — 아래 mods 참고 |
| `hangul-wait/` | X (`install.sh`가 만들어 설치) | 한/영 전환 직후 첫 글자가 이전 언어로 나오는 것 막기, 창 정렬(⌥←→↑), ⌃⌥⌘ 감지 — 아래 키보드 참고 |
| `app-keys/` | X (`install.sh`가 만들어 설치) | ⌥1 cmux · ⌥2 Safari · ⌥3 카카오톡, 화면 속 글자 복사, 단축키 안내 창 — 아래 키보드 참고 |
| `fonts/<이름>/` | X | 직접 만든 폰트 — 각 폴더의 `README.md`에 적용 방법 |

구조 설명을 **문서로 적어두지 않는다.** 문서는 파일이 바뀌는 순간 낡지만
`harness-tree`는 매번 실제 상태를 읽으므로 틀릴 수 없다.

### `claude/` — 전역 심링크 대상

| 경로 | 역할 |
|------|------|
| `settings.json` | 훅·플러그인·statusLine·model·mods 경로 등 전역 설정 |
| `hooks/guard-dangerous-bash.sh` | 위험 명령어 차단 (PreToolUse/Bash) |
| `hooks/guard-sensitive-files.sh` | 민감 파일 접근 차단 (PreToolUse/Read\|Edit\|Write) |
| `hooks/log-test-failure.sh` | 테스트/빌드 실패 로그 축적 (PostToolUseFailure/Bash) |
| `hooks/notify-stop.sh` | 완료 시 macOS 알림 (Stop) |
| `hooks/check-settings-drift.sh` | 심링크 끊김 감지 (SessionStart) — 정상이면 침묵 |
| `hud/statusline-wrapper.sh` | ponytail 배지 + OMC HUD를 한 상태줄로 합침 |
| `.omc/hud-config.json` | HUD 표시 프리셋 |
| `agents/*.md` | verified-team 에이전트 정의 (5개) + `designer-agent` (문서·자료 디자인) + `music-theory-agent` (음악이론) + `quant-manager` (주식·퀀트) + 게임 제작 3개(`sprite-artist`·`game-composer`·`playtest-bot`) |
| `memory/` | 자동 메모리 — 모든 프로젝트가 공유하는 단일 기억 |
| `skills/<이름>/` | 내가 만든 전역 스킬 (`claude/skills/README.md` 참고) |

**스킬은 폴더 전체가 아니라 하나씩 링크한다.** `~/.claude/skills/synced/`는 claude.ai가
내려받아 관리하는 영역이라 저장소로 끌어오면 동기화와 충돌하기 때문이다.
`install.sh`는 `claude/skills/` 아래 있는 것을 **자동으로 집으므로** 스킬을 추가할 때
목록을 고칠 필요가 없고, 저장소에서 스킬을 지우면 남은 끊어진 링크도 걷어낸다.

**메모리를 한 곳으로 모은 이유**: 기본값은 작업 디렉토리마다 따로 쌓는다
(`~/.claude/projects/<경로>/memory/`). 그래서 `project_orbit.md`가 `Developer/` 밑에만 쌓여
정작 `work/orbit`에서 작업할 때는 보이지 않았다. `settings.json`의
`autoMemoryDirectory: "~/.claude/memory"` 로 통합했고, 그 경로가 이 저장소를 가리킨다.
**단 이 저장소는 공개(GitHub `Shin-junyeob/settings`, 2026-10-21~)라 `claude/memory/`는 `.gitignore`로 뺐다 —
기억은 git으로 백업되지 않는다.** 공개 전 기록(메모리 포함)은 비공개 `Shin-junyeob/my-claude-settings`와
로컬 `.git-private/`(`git --git-dir=.git-private` 로 열람)에 남아 있다. 공개 기록은 그 내용을 빼고 새로 시작했다.

에이전트는 **반드시 `~/.claude/agents/`에 있어야** 하위 저장소에서도 인식된다
(`~/Developer/CLAUDE.md`의 "확인된 사실" 참고). 그래서 실체는 여기 두고 링크로 내보낸다.

### 에이전트 5개가 하는 일

**질문마다 "무엇이 이 질문을 닫아주는가(검증기)"를 먼저 정하고, 그 증거를 만들 수 있는
전문가에게 위임하며, 증거가 없으면 답을 지어내지 않고 "미해결 + 이유"를 반환한다.**

`verify-router`가 검증 계층을 고르고 나머지 넷에 위임한다 — `machine-verifier`(pyright·실행·빌드),
`numeric-verifier`(uv+numpy/sympy를 독립 두 경로로), `source-verifier`(1차 출처 2개 교차),
`independent-checker`(로컬 ollama = 다른 가중치 모델의 동의).

규칙은 전부 각 `claude/agents/*.md` 안에 있다. 설계 의도와 v0에서 바뀐 이유는 커밋 `036ef76` 참고.

**`designer-agent`**(2026-10-22) — 검증 팀과 별개로, PDF·HTML·Markdown·PPTX·DOCX 같은 문서·자료를 디자인 스킬
(`theme-factory`·`frontend-design`·`impeccable`·`diagram-design`·`dataviz`·`pptx/pdf/docx`)로 만들고, 넘기기 전에
이미지로 뽑아 직접 확인한다(HTML은 `agent-browser` 두 폭 스크린샷 + `impeccable detect`). 공유 링크 공개는 메인 세션이 한다.
새 에이전트는 `install.sh`의 `PATHS`에 한 줄 더하고 `./install.sh` — 스킬과 달리 자동으로 집지 않는다.
**에이전트가 불리는지는 설명(description)이 정한다.** 처음 설명("결과물의 모양이 중요할 때 사용")으로는 "마크다운 문서 만들어줘"·"html로
저장해줘"·"ppt 만들어줘" 같은 단순 요청에서 0/6 — 메인이 직접 Write하거나 pptx 스킬을 불렀다. 설명을 "Use PROACTIVELY"와 단순 요청 예시로
바꾸자 6/6, 제외로 적은 저장소 README 수정·대화 요약은 직접 처리 4/4(2026-10-22, `claude -p`로 첫 도구 호출을 기록해 실측).
새 에이전트를 만들면 이렇게 실제 요청으로 불리는지부터 잴 것 — `claude -p`의 표준입력은 막을 것(`stdin=DEVNULL`), 안 그러면 넘긴 스크립트가 프롬프트에 섞인다.

**`music-theory-agent`**(2026-11-03, game 세션의 음악 루프 게임용으로 만들었지만 전역) — 음계·코드·화성 진행·음정·이명동음·편곡 판단을
`music21`(`uv run --with music21`, 10.5.2)로 계산해 확인하고 프로젝트 테스트 케이스로 넘긴다. 오디오·UI 구현은 안 한다.
**에이전트는 항상 전역으로 만든다**(사용자 결정 — 언제 또 쓸지 모른다). 호출 실측: 예시를 넣은 'Use PROACTIVELY' 설명으로도 1/4 — 메인이 저장소를
먼저 훑고 직접 Write·판단했다. "메인이 직접 읽어 판단하거나 Write하지 말고 **저장소를 살펴보기 전에 먼저** 맡긴다"를 넣자 4/4, 제외 2/2.
첫 도구 호출만 재면 메인의 사전 탐색(Bash) 때문에 0으로 보이니 **도구 호출 몇 개(8개·3분)까지** 따라가서 잴 것.
실사용 확인(같은 날, game `Theory.swift` 읽기 전용 검토, 약 1분): 12근음 × 4종류 48경우를 music21과 대조해 불일치 0, 복사본을 `swiftc`로
따로 실행해 실제 출력까지 맞춰 봄. 이론 밖의 결함(음수 근음에서 음이 빠짐)도 찾아 Swift Testing 케이스로 넘김 — 의도대로 '계산으로 확인 → 테스트로 넘김'이 됨.

**`quant-manager`**(2026-11-06, 전역) — 주식·ETF·포트폴리오·백테스트·리스크·예측 모델 평가를 `uv run --with yfinance --with pandas …`로
실제 데이터를 받아 계산해 확인하고 스크립트·테스트로 넘긴다. 미래 정보 누수·생존 편향·walk-forward·purge·smearing·비용·과최적화 규칙과
Orbit 실측(방향 예측 AUC 0.5 근처, 변동성만 예측됨)을 지침에 넣었다. 주문 실행·증권사 API·"사라/팔아라" 단정은 안 한다.
호출 실측(Orbit에서 `claude -p`, 도구 8개·3분까지): 처음 설명으로 맡김 5/6 — "모멘텀 백테스트 해봐"에서 메인이 저장소를 훑고 Write. 설명에
"백테스트·계산 스크립트를 메인이 직접 Write하거나 Bash로 돌리지 말고"를 더한 뒤 재측정에서 백테스트·샤프 질문 2건이 또 Bash·Write로 보였지만,
**시험이 `--permission-mode plan`이라 그 Write는 계획 파일이었고 두 계획 모두 계산을 quant-manager에 맡기는 내용**이었다(실제 계산은 메인이 안 함).
그래서 맡김 6/6, 제외 2/2(차트 색 바꾸기·`make worker` 위치). **plan 모드로 잴 땐 Write가 계획 파일인지, 그 안에 위임이 있는지까지 볼 것.**

**게임 제작 에이전트**(2026-12-07 재구성, 전역) — 예전 `game-*` 6개(2026-12-01)는 지우고 Claude Code Game Studios(CCGS, MIT) 방식으로 바꿨다.
- 이 저장소에 있는 것: `sprite-artist`(sprite-gen `pixel-draw`로 도트를 그림) · `game-composer`(코드로 곡을 쓰고 무료 신시사이저로 소리 파일) ·
  `playtest-bot`(Godot 게임을 자동으로 돌려 캡처·로그·수치). 셋 다 설명에 '**첫 번째 행동으로** 부른다'를 넣었다.
- 저장소에 없는 것: CCGS 에이전트 26개(art-director·systems-designer 등)는 남의 글이라 이 맥에서만 만들어 `~/.claude/agents/`에 실파일로 둔다 —
  만드는 스크립트는 저장소 밖(`~/.local/share/ccgs-local/`), 한국어 규칙과 'Use PROACTIVELY' 설명을 덧붙인다.
- 호출 시험은 일반 모드로 잴 것 — **계획 모드는 Explore를 먼저 쓰게 만들어 낮게 나온다**(예전 game-* 실측: 같은 문장이 계획 모드 실패, 일반 모드 통과).

## mods와 cmux 화면

### 구성

- **mods** — `~/Developer/personal/working_place`(별도 git 저장소, GitHub `Shin-junyeob/working_place`).
  `pane-tools`(`/mods` 허브·메모·테트리스·포켓몬) + `long-run-watch`(긴 명령 예상시간·초과 알림).
  `settings.json`의 `env.CLAUDE_CODE_PLUGIN_DIRS`로 불러와서 파일을 고치면 바로 반영되고 `git push/pull`로 PC끼리 맞춘다.
  새 맥이면 그 저장소의 `bash install.sh` 한 줄로 이 설정이 만들어진다(심링크된 `settings.json`도 지원, `52e3e2a`).
  **mods 작업은 `pokemods` 세션(작업 폴더 working_place)이 맡는다**(2026-12-12 사용자) — 작업 방식은 그 저장소 `CLAUDE.md`.
  이 파일엔 이 맥에 붙이는 방식(cmux ③·`/mods` 신호 파일·자동 업데이트·자판)만 남긴다.
- **cmux 기본 레이아웃** — `~/.config/cmux/cmux.json`의 `orbit-dev`(앱 실행·`cmd+n` 기본값, 그림은 그 파일 맨 위).
  ① `claude agents` | ② 세션 활동 피드(`feed.py`) / ③ mods 허브 | ④ Orbit(`localhost:3000`) / ⑤ 터미널.
  ②는 2026-10-21 `claude agents`에서 피드로 바꿨다 — 다른 PC(tmux)는 `/mods`가 `feedTarget` 패널에 피드를 띄우지만
  cmux에선 그 장치가 없어서 ③처럼 지킴이가 지킨다(`cmux-mods-pane.sh feed`, 2026-12-22 — 그 전엔 닫히면 셸만 남아 `/mods`를 쳐도 안 떴다).
  ③은 처음 **22줄**(테트리스 판 20 + 테두리 2)에 맞췄다가, 포켓몬 오른쪽 버튼이 좁아 보여 사용자가 ②쪽으로 넓혀 **24줄**이 됐다(2026-11-10) — 비율 0.763 / 0.355, 이 맥 창 크기에서 실측(② 12 · ③ 24 · ⑤ 10줄). 0.355 는 이전 값(0.393 → 13:22)에서 줄 수로 환산한 값이라 `sett` 로 새로 열면 한 줄쯤 다를 수 있다.
  패널을 직접 조절할 땐 `cmux resize-pane --pane <ref> -U|-D --amount <px>`(단위는 픽셀, 그 방향으로 경계를 민다).
  CLI의 `cmux workspace create`는 기본값을 적용하지 않으므로 지금 화면에 적용하려면 `--layout`으로 그 JSON을 넘긴다.
  터미널에서 **`sett`**(`~/.zshrc` 함수, 저장소 밖)가 이걸 한다 — 실행할 때마다 `cmux.json`의 `actions.orbit-dev`를 읽어 새
  워크스페이스로 열고 넘어간다(2026-10-22). 새 쪽에도 ①이 생기지만 데몬은 옛 ①에 묶여 있으니, 옛 워크스페이스를 닫으면 아래 복구 A.
- **③ 허브는 ①에 열린 세션을 따라간다** — `--follow-pane cmux:0`(이 워크스페이스의 0번 패널, working_place `6361812`).
  패널은 번호로 찾는다: `surface:N`은 cmux를 켤 때마다 바뀌지만 레이아웃 순서는 그대로다.
  그래서 ①엔 레이아웃에서 이름을 붙이지 않는다 — 탭 제목이 '열린 세션 이름'이어야 ③이 읽는다.

### 동작 규칙

- ③은 `cmux-mods-pane.sh`가 지킨다: 허브를 띄우고, 닫히면 신호 파일(`~/.claude/pane-tools/mods-slot.signal`)을
  기다렸다 다시 띄운다. **`/mods`는 cmux를 건드리지 않고 신호 파일만 만든다**(`pluginConfigs."pane-tools@inline"`의
  `launcher: command`에 `touch … # {cmd}`). 새로 나누지 않으니 패널이 늘지 않고, 허브가 떠 있는 동안 들어온
  `/mods`는 버린다(안 그러면 닫자마자 다시 열림).
  **허브를 닫으면 ③은 평소 터미널(zsh, `~/.zshrc` 그대로)이 된다**(2026-10-28 — 그 전엔 빈 화면으로 신호만 기다려 칸이 놀았다).
  지킴이가 뒤에서 신호를 보다가 오면 그 zsh에 USR1을 보내 끝내고 허브를 다시 띄운다(명령이 도는 중이면 끝난 뒤). 셸에서 `exit`해도
  허브로 돌아온다. 그 zsh는 `ZDOTDIR=~/.claude/pane-tools/slot-zsh`(지킴이가 매번 만듦)로 떠서 평소 설정을 읽은 뒤 신호 처리만 더한다.
  **허브의 `[ 설정 ]`에서 '띄울 곳'은 바꾸지 말 것** — 거기서 고른 값(`launcher`·`command`·`followPane` 등)은
  `~/.claude/pane-tools/settings.json`에 적히고 `/mods`가 `/config`의 `pluginConfigs`보다 **먼저** 쓴다(working_place `886dc85`).
  바꾸면 위의 신호 파일 방식이 덮여 ③ 고정이 풀린다. 되돌리려면 그 파일에서 해당 키를 지운다.
- **②도 같은 `/mods` 신호에 다시 뜬다**(2026-12-22). 신호 파일을 만들고 지우는 건 ③ 몫이고, ②는 파일을 지우지 않고 **닫힌 시각보다 새로 찍혔는지만**
  본다 — 그래서 `/mods` 설정은 그대로고 이미 열린 세션에도 통한다. Ctrl+C로는 안 닫히고 `q`로만 닫힌다. 로그는 `~/Library/Logs/cmux-feed-pane.log`.
  지킴이가 꺼졌으면 ②에서 `bash ~/Developer/personal/settings/cmux-mods-pane.sh feed`.
- **세션 안에서 cmux를 직접 부르지 않는다.** 백그라운드 세션은 Claude 데몬 아래서 돌고, cmux 소켓 기본값 `cmuxOnly`는
  그 데몬을 띄운 패널이 살아 있을 때만 접근을 허락한다. 그 패널이 사라지면 데몬 아래 세션 **전부**의 cmux 명령이
  `Access denied - only processes started inside cmux`로 막힌다(실측). 처음엔 `/mods`가 세션에서 ③ 탭을 직접
  교체했다가 이것 때문에 지금 방식으로 바꿨다. 접근을 넓히는 `allowAll` 류 설정은 같은 사용자의 아무 프로세스나
  터미널에 키를 쳐 넣게 되므로 쓰지 않는다.
- **mods는 세션이 시작할 때만 붙는다.** `CLAUDE_CODE_PLUGIN_DIRS`와 `pluginConfigs`는 프로세스 시작 시점에만 읽히고,
  `/reload-plugins`는 마켓플레이스 플러그인만 다시 읽는다(실측: 8개만 재로드, mods 0). 설정을 바꾼 뒤엔 세션을 새로
  열어야 하고, mods가 붙기 전에 쓴 토큰은 포켓몬에 쌓이지 않는다.
- **mods 코드 수정·PR·시험·반영(허브 자동 재시작, `git switch -C main origin/main`)은 working_place `CLAUDE.md`** 에 있다.
- **mods 자동 업데이트** — 이 맥도 cron으로 10분마다·켤 때(`@reboot … --boot`, 네트워크를 2분까지 기다림) `extras/autopull.sh`가
  GitHub에서 받는다(2026-10-22 등록, `install.sh --auto-pull`과 같은 두 줄을 `crontab`에 직접 — 그 스크립트를 통째로 돌리면
  `/mods` 띄울 곳 설정까지 다시 써서 ③ 고정이 덮일 수 있어서). 기록은 `~/.claude/pane-tools/autopull.log`, 받을 게 없으면
  아무것도 안 적는다. 이 맥에 커밋 안 한 수정·안 올린 커밋이 있으면 받지 않고 그 사실만 적는다. cron 최소 환경에서 SSH 받기 되는 것과
  cron이 실제로 작업을 돌리는 것까지 확인함(받음 4개 → `680a6fc`).
- **동료 그림** — 허브에 PokeAPI 도트를 3줄 크기로 띄운다. 허브가 시작할 때 터미널에 물어 방식을 고른다:
  Kitty 그래픽(cmux — 2026-10-20 질의·눈으로 확인) → Sixel(Windows Terminal·WezTerm, tmux 안에선 그 패널만 passthrough —
  다른 PC에서 추가, working_place `828bd0d`) → 둘 다 아니면 `▀▄` 칸. 컬러/회색은 PC마다
  `~/.claude/pane-tools/settings.json`의 `"sprite"`(포켓몬 모드에서 `c`) — 이 맥은 `color`, 회사 PC는 `gray`.
  그림 파일은 처음 쓸 때 `~/.claude/pane-tools/sprites/`로 받는다(저장소 밖, 런타임).
- **③에 들어오면 영문 자판, 나가면 원래 자판** — 한글 입력기는 자모 하나를 '조합 중'으로 잡아 둬서 단축키를 두 번 눌러야
  했다(프로그램 쪽에선 못 고침). 그래서 허브·포켓몬·테트리스가 터미널 포커스 신호(`ESC[?1004h` → `ESC[I`/`ESC[O`, cmux는
  패널마다 보냄 — 확인함)를 받아 `macism`으로 자판을 바꾼다. 들어오기 전 자판은 `~/.claude/pane-tools/input-source.saved`에
  두고 나갈 때·메모장을 열 때·허브를 닫을 때 되돌린다. `macism`은 `brew install laishulu/homebrew/macism`(작성자 GitHub 릴리스
  바이너리, sha256 고정 — 2026-10-21 설치). 영문 자판 id는 `com.apple.keylayout.ABC`. 한글로 되돌리는 데 0.27초, 영문 0.06초.
  허브를 두 개 띄우면 같은 저장 파일을 두고 서로 자판을 바꿔 엉킨다(시험 중 실측).
- **macOS에서 curses 화면의 반복 글자가 `�`로 깨지면** — cmux의 terminfo(`TERMINFO=/Applications/cmux.app/…`)엔
  `rep`(같은 글자 N번 반복)가 있는데, Homebrew Python이 쓰는 macOS 기본 ncurses 6.0(2015)은 `rep`로 `░` 같은
  여러 바이트 글자를 보낼 때 마지막 바이트만 보낸다(2026-10-20, `script`로 기록: `E2 96 91` → `91 ESC[6b`). 글씨체 문제가
  아니다 — `cmux read-screen`에 U+FFFD로 찍히면 이것. mods는 `memo.py`가 curses 전에 `TERMINFO`를 빼 시스템 설명(rep 없음)을
  쓰게 해 막았다(working_place `8bb3419`). 다른 curses 도구를 cmux에서 돌릴 때도 같은 함정이 있다.
- cmux 0.64의 `new-surface`엔 `--command`가 없다(모르는 옵션을 조용히 무시). GitHub 문서가 설치 버전보다 앞서 있으니
  `cmux <명령> --help`로 설치된 쪽을 확인할 것.

### 고장 시 복구 — 세션들의 cmux 접근이 끊겼을 때

cmux는 '자기 아래에서 시작된 프로세스'만 받아 준다. 원인은 두 가지고, 어느 쪽인지는 `claude daemon status`의
origin(데몬을 띄운 쪽)과 끊긴 세션의 조상(`ps -o ppid=`를 따라 올라가 cmux가 나오나)으로 가린다.

**A. 데몬 자체가 cmux 밖에 묶였다 — 모든 세션이 끊김.** 데몬은 ①의 `claude agents`가 띄워 ①에 묶여 있다.
Mac 재부팅은 데몬도 같이 죽고 ①에서 다시 뜨니 문제없고, ①을 닫거나 Mac은 켜둔 채 cmux 앱만 재시작하면 생긴다.

1. 모든 세션이 쉬는 중인지 확인하고 `claude daemon stop --any` (세션도 함께 종료, 대화는 보존)
2. 살아 있는 ①의 `claude agents`가 새 데몬을 스스로 띄운다 — 확인: `claude daemon status`의 origin
3. 데몬 밖에 고아로 남은 `claude bg-pty-host`는 `kill`
4. **데몬을 내린 뒤엔 죽은 표식을 가진 프로세스에서 `claude`를 부르지 말 것** — 데몬이 없으면 그 프로세스의 환경으로
   새 데몬이 떠서 같은 문제가 반복된다

(2026-10-19 실행·검증: 새 데몬의 부모와 cmux shim이 모두 ①이었고 세션들의 접근이 돌아왔다.)

**B. 데몬은 ①에 그대로인데 예전부터 돌던 세션만 끊김 — Claude CLI 자동 업데이트 뒤.** 업데이트되면 데몬이
`cause=upgrade`로 내려갔다 ①에서 다시 뜨는데(`~/.claude/daemon.log`), 그 전부터 돌던 세션의 `bg-pty-host`는
launchd(1) 밑 고아로 넘겨져 cmux 조상이 끊긴다. 새로 여는 세션은 정상(2026-10-20 실측: 2.1.303 → 2.1.304, 06:42).
데몬은 건드리지 말고 **그 세션만 다시 띄운다** — `claude stop <id>` 뒤 `claude --bg --resume <전체 sessionId>`(새 데몬이
① 환경으로 띄운다, 대화 보존). **`--resume`엔 `claude agents --json`의 `sessionId`(전체, 소문자)를 줄 것** — 짧은 id(`e34434d7`)를
주면 그 세션을 잇지 않고 대화 복사본을 새 id로 만든다(2026-10-20 실측, `f25b6320`이 생김). 자기 자신을 재시작할 땐 세션 안에서 바로 부르지 말고, 분리된 감시 프로세스가 턴이 끝나길
기다렸다 실행한다(로그 `~/Library/Logs/claude-restart-<id>.log`).
**자동 업데이트는 켜 둔다**(2026-10-21 결정) — 끄면 이 끊김은 사라지지만 새 버전을 늦게 받는다. 업데이트는 거의 매일 있어
(10-20 2.1.304, 10-21 2.1.306) 그때마다 B로 그 세션만 다시 띄운다.

**③ 지킴이가 꺼졌을 때**(`/mods`를 쳐도 ③에 허브가 안 뜸 — 허브를 닫으면 ③이 셸이 되는 건 정상이니, 로그의 마지막 줄이
'종료 (exit …)'인지로 가린다): ③에서
`bash ~/Developer/personal/settings/cmux-mods-pane.sh`를 다시 실행한다. 원인 모르게 두 번 꺼져서(2026-10-20·21) 지킴이가
`~/Library/Logs/cmux-mods-pane.log`에 시작·허브 종료 코드·끝난 이유(Ctrl+C / TERM·HUP)를 남긴다 — 또 꺼지면 이것부터 본다.
그 로그로 원인이 드러났다: 허브가 닫히면 지킴이가 '(Ctrl+C: 이 자리 끝내기)'를 띄웠는데, 이걸 해야 할 일로 읽고 눌러서 지킴이가
꺼졌다(2026-10-28 00:07·00:13 — 사용자 확인, 10-20·21의 원인 모를 꺼짐도 아마 같은 것). 그래서 닫힌 화면엔 `/mods` 안내만 두고
Ctrl+C는 언급하지 않으며, **Ctrl+C 한 번은 무시하고 로그에 '한 번 — 무시'로 남기고, 3초 안에 두 번 눌러야 끝난다.**
교훈: 대기 화면의 안내 문구는 '할 일'로 읽힌다 — 끝내는 방법처럼 하면 안 되는 일을 적지 말 것.
**허브 종료가 exit 1 → 127이면 Homebrew Python이 지워진 것**(2026-10-27 실측). mods는 `python3`(Homebrew)로 도는데, 그 Python이
다른 패키지의 의존성으로만 깔려 있으면 그 패키지를 `brew upgrade`할 때 옛 버전(3.14)이 지워지고, `brew uninstall`할 때 자동 정리로
통째로 지워진다(그날 다른 세션이 Ollama를 올렸다가 공식 앱으로 바꾸며 둘 다 일어남). 돌던 허브는 버티다가 스스로 재시작하는
순간(`os.execv`) 실행 파일이 없어 죽고, 지킴이 bash는 옛 경로를 기억해 127로 실패한다. `brew install python3`로 **직접 설치**해
'요청해서 설치'로 표시했다(이러면 자동 정리가 안 지운다) — 그 뒤 ③ 지킴이와 ② 피드를 다시 띄운다. 다른 세션에서 brew로
패키지를 올리거나 지울 땐 이 영향을 함께 볼 것.

## 관리하지 않는 것 (의도적 제외)

- `hud/omc-hud.mjs`, `hud/lib/` — oh-my-claudecode 플러그인 정본 템플릿의 복사본.
  플러그인 업데이트마다 낡으므로 `/oh-my-claudecode:hud setup`으로 재생성한다.
- `~/.config/cmux/cmux.json` — cmux 자체 설정이라 여기 두지 않는다. 바꾸기 전엔 `.bak-<시각>` 백업을 남긴다.
- 런타임 상태·캐시·기록 — `.ponytail-active`, `daemon*`, `sessions/`, `projects/`,
  `plugins/`, `history.jsonl`, `shell-snapshots/`, `telemetry/`, `~/.claude/pane-tools/` 등 전부.

## 알아둘 것

**심링크 드리프트** — `settings.json`의 심링크가 실제 파일로 바뀌어 저장소가 낡는 것. Claude Code 자체의 쓰기
(`/model`, `/config` 등)는 **링크를 따라가서 써서 끊지 않는다**(2026-10-19 실측). 끊는 건 `os.replace`·rename으로
파일을 바꿔치기하는 외부 도구다(예: 고치기 전의 working_place `install.sh`).

`check-settings-drift.sh`(SessionStart 훅)가 세션 시작마다 자동으로 잡아낸다. 정상이면
아무 말도 하지 않고, 끊겼을 때만 경고한다.

**경고가 뜨면 `./install.sh`부터 돌리지 말 것.** 드리프트는 그 실제 파일에 저장소가 모르는
변경이 들어있다는 뜻이므로, 먼저 내용을 확인해 저장소에 반영한 뒤 재링크해야 한다.
순서를 바꾸면 그 변경이 사라진다. (자동 복구를 넣지 않은 이유가 이것이다.)

**위험 명령 훅의 강제 push 검사는 안전망이지 보안 경계가 아니다**(2026-11-05). `.*` 정규식은 같은 줄 뒤의 `pgrep -f`까지 막았고,
좁히자 `2>&1`의 `&`에서 멈춰 리다이렉트를 끼운 강제 push가 빠져나갔다. 지금은 python `shlex`로 셸처럼 나눠 그 `git … push`
명령만 본다(줄인 긴 옵션 `--mirr`, `+refspec`, `-c`·`git config`의 원격 push·mirror 설정, `eval`·`bash -c` 문자열, `$GIT` 포함 — 시험 48개:
`python3 claude/hooks/tests/guard_run.py claude/hooks/tests/guard_cases.txt`). 고칠 때마다 보안 검토가 새 우회를 냈고, 매번 새 오탐도 생겼다 — 따옴표 안에 강제 push
문구가 있으면 막히고(감수), **`for p in $(pgrep -f …)`처럼 git과 무관한 `$(…)` 안의 `-f`도 막히는 오탐이 남아 있다** — git 자리를
'이름이 git 이거나 맨 앞 명령 자리가 변수·치환일 때'로 좁히면 풀린다. `-f` 가 없어도 `cp a b-$(date +%Y%m%d%H%M%S)` 처럼 `$(…)` 가 섞인 명령이 막힌 적이 있다(2026-11-09) — 막히면 치환을 빼고 단계를 나눠 돌린다. Claude가 자기 훅을 고치는 건 자동 판단이 막으니 사용자가 직접 고친다.
진짜 막는 수단은 GitHub 브랜치 보호(main 강제 push 금지)다 — 걸지는 사용자가 정할 일(미정).
훅을 시험할 땐 강제 push 문구를 명령에 직접 쓰지 말고 파일로 넘길 것 — 훅이 시험 명령 자체를 막는다.

**`.claude/settings.json`에 `bgIsolation: none`을 둔 이유** — 이 저장소는 작업 트리 자체가
실제 배포 상태다(`~/.claude/`의 심링크가 이 경로를 직접 가리킨다). 백그라운드 작업을
워크트리로 격리하면 심링크가 낡은 파일을 가리켜 검증이 무의미해지므로 이 저장소에 한해 끈다.

## 도구 설치 상세 (2026-12-13 루트 `~/Developer/CLAUDE.md`에서 옮김 — 루트엔 규칙만 남김)

**Ollama** — 공식 앱(`/Applications/Ollama.app`, 0.40.11, 자동 업데이트)으로 설치(2026-10-27 Homebrew판에서 전환). Homebrew판은 MLX 엔진용
형식강제 라이브러리(`libollama_xgrammar.dylib`)가 빠진 채 빌드돼서, MLX로 돌아가는 모델(직접 학습해 `ollama create --experimental`로 넣은 모델,
`-mlx` 태그)에 JSON 스키마(`format`)를 주면 "structured output is unavailable"로 실패함. 기존 서비스 설정(`OLLAMA_FLASH_ATTENTION=1`,
`OLLAMA_KV_CACHE_TYPE=q8_0`)은 `~/Library/LaunchAgents/local.ollama-env.plist`가 로그인 때 `launchctl setenv`로 걸어줌. CLI는 `/usr/local/bin/ollama`(앱이 설치).
Homebrew `python3`(3.15)는 mods 허브용으로 `brew install python3`로 직접 설치해 둠(2026-10-28) — 다른 패키지 의존성으로만 깔려 있다가 Ollama를 brew에서
지울 때 자동 정리로 사라져 허브가 죽었다.

**REA**(https://github.com/morluto/rea, 2026-10-19) — CLI `rea`(npm 전역, `rea update`로 갱신) + 사용자 범위 MCP(`~/.claude.json`의 `mcpServers.rea`) +
스킬 `~/.claude/skills/reverse-engineer-anything`(이 저장소 밖 실폴더). 네이티브 분석용 **Ghidra 12.1.4**는 Homebrew로 설치하고 `brew pin ghidra`로 고정 —
REA가 12.1.x만 받기 때문. MCP 환경변수는 버전이 박히지 않는 경로(`/opt/homebrew/opt/ghidra/libexec`, `/opt/homebrew/opt/openjdk@21/...`)로 직접 등록함 —
`rea setup`은 `JAVA_HOME`을 버전 번호가 들어간 Cellar 경로로 적어서 `brew upgrade` 때 깨진다. Frida(실행 중 앱 계측)는 설치 스크립트를 허용하지 않아 미사용.

**agent-browser**(https://github.com/vercel-labs/agent-browser, Apache-2.0) — `brew install agent-browser`(homebrew-core, `brew upgrade`로 갱신) +
`agent-browser install`(Chrome for Testing → `~/.agent-browser/browsers/`) + 스킬 `~/.claude/skills/agent-browser`(`npx skills add vercel-labs/agent-browser -g -a claude-code`,
이 저장소 밖 실폴더 — 얇은 안내 파일이고 실제 지침은 `agent-browser skills get core`가 설치 버전에 맞춰 내준다). 기본은 창 없이 새 브라우저(로그인 없음).
MCP 모드(`agent-browser mcp`)는 세션마다 도구 설명이 실려 쓰지 않음. 사용 기준은 루트 CLAUDE.md에 둔다 — `npx skills update`가 `SKILL.md`를 덮어쓰기 때문.

**디자인 스킬 3종**(2026-10-22, 모두 `~/.claude/skills/` 이 저장소 밖 실폴더, 설치 전 내용 확인): `theme-factory`·`frontend-design`(anthropics/skills, Apache-2.0,
실행 파일 없는 문서 — `npx skills add anthropics/skills -s … -g -a claude-code`, 갱신 `npx skills update`) · `impeccable`(pbakaus/impeccable, Apache-2.0).
**impeccable은 스킬만 깔고 플러그인 훅은 뺐다** — 플러그인으로 깔면 모든 프로젝트에서 세션 시작·파일 수정마다(5초)·응답 끝마다(최대 30초) 탐지기가 돈다.
**`npx skills`로 깔면 범용 사본(`.agents/skills/…` 경로가 박혀 명령이 깨짐)이 들어오므로 Claude Code 사본 `plugin/skills/impeccable`을 직접 복사했다 — 갱신도
`npx skills update` 말고 저장소에서 그 폴더를 다시 복사할 것.** 탐지 엔진(Rust, 소스 공개)은 처음 쓸 때 GitHub 릴리스에서 sha256 확인 후 받는다(0.1.16).
익명 사용 기록은 `settings.json` env `IMPECCABLE_NO_TELEMETRY=1`로 끔.

**diagram-design** 플러그인(https://github.com/cathrynlavery/diagram-design, MIT, 2026-10-22) — 스킬 7개·훅/MCP 없음, 세션마다 약 600토큰.
설치 전 스킬 스크립트에 외부 통신·명령 실행 없음 확인. PNG 내보내기는 Playwright 필요(미설치).

**끈 플러그인**(2026-12-13 `/doctor`, 설치 이후 사용 0회): `commit-commands`, `context7`(MCP는 그 전부터 꺼져 있었음), `claude-md-management`.
다시 켜려면 `claude/settings.json`의 `enabledPlugins`에서 `true`로.

**키보드**(2026-12-29) — 한/영 전환은 F18(시스템 설정 '이전 입력 소스 선택'). 맥 Caps Lock은 길게 누르면 대문자 고정이라 외장 키보드의 Caps Lock을 F18로 바꿨다.
NUT65는 키보드 안에 저장(VIA, Caps Lock = `KC_F18`. 아래 프로그램이 없는 맥에서 쓸 땐 Caps Lock을 매크로 M0(F18 + 80ms 쉬기, 남겨 둠)으로 — 배치는 `~/Developer/docs/keyboard/nut65-shortcuts.html`,
바꾸기 전 값은 같은 폴더 `nut65-backup-20261229.json`). AULA F87 Pro(VIA 안 됨)와 맥북 키보드는
`hangul-wait/install.sh [ms]`가 맡는다: `local.capslock-f18`이 `hidutil`로 Caps Lock→F18(20초마다 — 다시 꽂으면 풀려서), `local.hangul-wait`(`~/Applications/HangulWait.app`)이
누르는 순간 F18을 뗀 것으로 보내고, 그 뒤 80ms 동안 다음 글자를 붙잡는다. **macOS는 F18을 누를 때가 아니라 뗄 때 전환한다**(실측: 떼고 14~44ms 뒤) —
그래서 기다리는 시간만 80→150ms로 늘렸을 땐 효과가 없었다. 다시 재려면 `HangulWait --probe`(launchctl submit으로, 한/영이 네 번 바뀐다). 손쉬운 사용 권한이 필요하고, 개발자 인증서로 서명해서 다시 만들어도 권한이 유지된다. 상태는 `~/Library/Logs/hangul-wait.log`('시작'이면 정상), 지우기는 `--remove`.
**앱 바로 가기**(2026-12-29) — `app-keys/install.sh`의 `APPS`에 적힌 앱을 ⌥숫자로 연다(이미 보고 있으면 아무 일도 안 함). 맥이 처리해서 어느 키보드에서나 된다.
앱을 바꾸면 `./install.sh`를 다시 실행, 로그는 `~/Library/Logs/app-keys.log`, 지우기는 `--remove`.
같은 프로그램이 **화면 속 글자 복사**(F19 = NUT65 `Fn`+`Insert`, 드래그한 곳을 맥 안에서 읽어 클립보드로 — 화면 기록 권한 필요)와 **단축키 안내 창**(F20)도 맡는다.
F20은 ⌃⌥⌘만 함께 눌렀다 떼면 `hangul-wait`가 보낸다(수정키만 누르는 조합은 등록 방식으로 못 받아서). 실행 중에 켠 권한은 프로그램이 알아채지 못하니 다시 띄울 것.
**화면은 프로그램이 직접 찍어야 한다**(ScreenCaptureKit) — `screencapture`를 불러 쓰면 권한이 켜져 있어도 앱 창이 빠지고 바탕화면만 찍혀 0자가 나왔다(실측).
글자 인식은 찍은 그대로가 가장 정확하다(D2Coding 14pt 포켓몬 이름 60개 중 58개 — 그림을 2~3배로 키우면 40~42개, 단어 목록을 줘도 그대로). 설치 뒤 첫 인식은 15초쯤 걸려 켜질 때 미리 한다.
**창 정렬**(⌥← 왼쪽 절반 · ⌥→ 오른쪽 절반 · ⌥↑ 꽉 채우기)은 `hangul-wait`가 창을 직접 옮긴다. 맥 기본 정렬(`fn`+`⌃`+`←`/`→`/`F`, symbolichotkeys 240·241·237)에 ⌥ 키를 연결해 봤더니
안 되는 앱이 있어 되돌렸다. 앱별 확인은 `HangulWait --place-test <pid>`. 대신 ⌥←/→ 단어 이동은 못 쓴다.
진단을 `launchctl submit`으로 돌릴 땐 끝나도 다시 실행되니 반드시 `launchctl remove`할 것 — 시험 창이 화면에 계속 떴다.
