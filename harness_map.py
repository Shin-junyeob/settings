#!/usr/bin/env python3
"""harness-tree --html — 이 맥의 Claude 지침 구조를 실제 파일에서 읽어 HTML 페이지 묶음으로 그린다.

전역 ~/Developer/CLAUDE.md 가 첫 화면(index.html). CLAUDE.md 마다 한 페이지, 그 안에서
  - 왼쪽: 전체 트리(CLAUDE.md 가 있는 폴더들, 부모 방향으로 물려받는 관계)
  - 가운데: 본문(Markdown 을 HTML 로) — 본문에 적힌 경로가 실제로 있으면 링크
  - 오른쪽: 이 폴더에 붙은 것(로컬 .claude 의 agents·skills·rules·hooks, @가져오기) / 위에서 물려받는 것
  - 매 세션 읽히는 양(이 폴더에서 시작하면 붙는 CLAUDE.md 줄 + @가져오기 + MEMORY.md 글자 수)과
    같은 문장이 여러 층에 있으면 경고.
문서를 적어 두지 않고 부를 때마다 새로 만든다 — 낡지 않게. 표준 라이브러리만.
"""
import hashlib
import html
import json
import os
import re
import sys

HOME = os.path.expanduser('~')
DEV = os.path.join(HOME, 'Developer')
CLAUDE = os.environ.get('CLAUDE_CONFIG_DIR', os.path.join(HOME, '.claude'))
OUT = os.path.join(HOME, '.cache', 'harness-map')
SKIP_DIRS = {'.git', 'node_modules', '.venv', '__pycache__', '.next', 'worktrees', '.omc', 'dist', 'build', '.claude'}
HIDE = ('study/claude-code-game-studios',)  # 참고용 원본 복제 — 실제로 쓰는 하네스가 아니다
SENSITIVE = re.compile(r'(^\.env|\.env$|secret|credential|\.pem$|\.key$|id_rsa|id_ed25519)', re.I)
LOCAL_KINDS = ('agents', 'skills', 'rules', 'hooks', 'commands')


def read(p):
    try:
        with open(p, encoding='utf-8') as f:
            return f.read()
    except (OSError, UnicodeDecodeError):
        return ''


def short(p):
    return p.replace(HOME, '~', 1) if p.startswith(HOME) else p


def page_name(p):
    return hashlib.sha1(p.encode()).hexdigest()[:12] + '.html'  # index.html 은 한눈에 보기(overview)


# ── 모으기 ────────────────────────────────────────────────────────────

def find_claude_mds(root=DEV, hide=HIDE):
    """root 아래 CLAUDE.md 경로들(가린 폴더·SKIP_DIRS 제외), 위에서부터."""
    out = []
    for d, dirs, files in os.walk(root):
        rel = os.path.relpath(d, root)
        dirs[:] = sorted(x for x in dirs if x not in SKIP_DIRS and not any((rel + '/' + x).lstrip('./').startswith(h) for h in hide))
        if 'CLAUDE.md' in files:
            out.append(os.path.join(d, 'CLAUDE.md'))
    return out


def parent_of(md, mds):
    """md 의 부모 = 바로 위 조상 폴더의 CLAUDE.md (없으면 None)."""
    d = os.path.dirname(os.path.dirname(md))
    while d == DEV or d.startswith(DEV + os.sep):
        c = os.path.join(d, 'CLAUDE.md')
        if c in mds:
            return c
        d = os.path.dirname(d)
    return None


def imports(md):
    """@가져오기 — 줄 맨 앞 @경로 (코드 블록 밖). 실제로 있는 파일만."""
    out, fence = [], False
    for line in read(md).splitlines():
        if line.startswith('```'):
            fence = not fence
        m = None if fence else re.match(r'\s*@(\S+)', line)
        if m:
            p = os.path.expanduser(m.group(1))
            p = p if os.path.isabs(p) else os.path.normpath(os.path.join(os.path.dirname(md), p))
            real = os.path.realpath(p)
            if os.path.isfile(p) and not SENSITIVE.search(os.path.basename(real)) and any(
                    real == r or real.startswith(r + os.sep) for r in (os.path.realpath(DEV), os.path.realpath(CLAUDE))):
                out.append(p)  # 트리 밖(~/.ssh 등)·민감 파일은 @가져오기여도 페이지로 그리지 않는다
    return out


def local_stuff(folder):
    """folder/.claude 의 종류별 파일들 {종류: [경로]} + settings.json 의 훅 이벤트."""
    base = os.path.join(folder, '.claude')
    got = {}
    for k in LOCAL_KINDS:
        d = os.path.join(base, k)
        if os.path.isdir(d):
            items = []
            for x in sorted(os.listdir(d)):
                p = os.path.join(d, x)
                if SENSITIVE.search(x) or x.startswith('.'):
                    continue
                if os.path.isdir(p):
                    s = os.path.join(p, 'SKILL.md') if os.path.exists(os.path.join(p, 'SKILL.md')) else p
                    items.append(s)
                else:
                    items.append(p)
            got[k] = items
    for s in ('settings.json', 'settings.local.json'):
        if os.path.isfile(os.path.join(base, s)):
            got.setdefault('settings', []).append(os.path.join(base, s))
    return got


def hook_events(settings_path):
    try:
        h = json.loads(read(settings_path) or '{}').get('hooks', {})
    except ValueError:
        return {}
    ev = {}
    for name, groups in h.items():
        for g in groups or []:
            for hk in g.get('hooks', []):
                ev.setdefault(name + (f" · {g['matcher']}" if g.get('matcher') else ''), []).append(hk.get('command', ''))
    return ev


def frontmatter(p):
    """맨 위 --- 블록의 name·description (첫 줄만)."""
    t = read(p)
    m = re.match(r'---\n(.*?)\n---', t, re.S)
    meta = {}
    if m:
        for k in ('name', 'description'):
            mm = re.search(rf'^{k}:\s*(.+)$', m.group(1), re.M)
            if mm:
                meta[k] = mm.group(1).strip().strip('"\'')
    return meta


def global_stuff():
    """~/.claude 전역 — 에이전트·스킬·훅·플러그인·메모리. 링크(저장소)인지 실물(외부 설치)인지."""
    g = {}
    for k in ('agents', 'skills'):
        d = os.path.join(CLAUDE, k)
        items = []
        if os.path.isdir(d):
            for x in sorted(os.listdir(d)):
                p = os.path.join(d, x)
                if x.startswith('.') or x == 'synced':
                    continue
                f = os.path.join(p, 'SKILL.md') if os.path.isdir(p) else p
                if not os.path.exists(f):
                    continue
                items.append((f, 'repo' if os.path.islink(p) else 'ext'))
        g[k] = items
    s = os.path.join(CLAUDE, 'settings.json')
    g['settings'] = s
    g['hooks'] = hook_events(s)
    try:
        g['plugins'] = sorted(k for k, v in json.loads(read(s) or '{}').get('enabledPlugins', {}).items() if v)
    except ValueError:
        g['plugins'] = []
    g['memory'] = os.path.join(CLAUDE, 'memory', 'MEMORY.md')
    g['drift'] = os.path.exists(s) and not os.path.islink(s)
    return g


# ── 크기·중복 ─────────────────────────────────────────────────────────

def chain(md, mds):
    """md 에서 시작하면 붙는 CLAUDE.md 줄(위 → 아래)."""
    out = []
    while md:
        out.insert(0, md)
        md = parent_of(md, mds)
    return out


def loaded(md, mds, memory):
    """(파일, 글자 수) — 이 폴더에서 시작하면 매 세션 읽히는 것."""
    files = []
    for c in chain(md, mds):
        files.append(c)
        files += [i for i in imports(c) if i not in files]
    if os.path.exists(memory):
        files.append(memory)
    return [(f, len(read(f))) for f in files]


def sentences(t):
    """중복 비교용 — 코드 블록 밖 줄을 목록 기호·꾸밈 빼고, 40자 이상만."""
    out, fence = set(), False
    for line in t.splitlines():
        if line.startswith('```'):
            fence = not fence
            continue
        s = re.sub(r'[*`_>#|]|^\s*(?:[-+]|\d+\.)\s*', '', line).strip()
        if not fence and len(s) >= 40:
            out.add(s)
    return out


def duplicates(files):
    """같은 문장이 둘 이상의 파일에 — [(문장, [파일들])]."""
    seen = {}
    for f in files:
        for s in sentences(read(f)):
            seen.setdefault(s, []).append(f)
    return sorted(((s, fs) for s, fs in seen.items() if len(set(fs)) > 1), key=lambda x: -len(x[0]))


# ── Markdown → HTML (제목·목록·굵게·코드·표·링크 정도) ─────────────────

def inline(t, base, known):
    t = html.escape(t, quote=False)

    def code(m):
        s = m.group(1)
        return f'<code>{link_path(s, base, known) or s}</code>'
    t = re.sub(r'`([^`]+)`', code, t)
    t = re.sub(r'\*\*([^*]+)\*\*', r'<strong>\1</strong>', t)
    t = re.sub(r'\[([^\]]+)\]\((https?://[^)\s"\'<>]+)\)', lambda m: f'<a href="{html.escape(html.unescape(m.group(2)))}">{m.group(1)}</a>', t)
    return t


def link_path(s, base, known):
    """본문의 `경로` 가 실제로 있으면 링크 — 페이지가 있으면 그 페이지, 없으면 원본 파일."""
    raw = html.unescape(s).strip()
    if not re.match(r'^[~./\w][\w./~@-]*$', raw) or '/' not in raw and not raw.endswith('.md'):
        return None
    for cand in (os.path.expanduser(raw), os.path.join(base, raw), os.path.join(DEV, raw)):
        cand = os.path.normpath(cand)
        if os.path.exists(cand):
            href = known.get(cand) or known.get(os.path.join(cand, 'CLAUDE.md')) or 'file://' + cand
            return f'<a href="{html.escape(href)}">{s}</a>'
    return None


def md_to_html(t, base, known):
    out, i, lines = [], 0, t.splitlines()
    para, lst = [], None

    def flush():
        nonlocal para, lst
        if para:
            out.append('<p>' + inline(' '.join(para), base, known) + '</p>')
            para = []
        if lst:
            out.append(f'</{lst}>')
            lst = None
    while i < len(lines):
        ln = lines[i]
        if ln.startswith('```'):
            flush()
            j = i + 1
            while j < len(lines) and not lines[j].startswith('```'):
                j += 1
            out.append('<pre>' + html.escape('\n'.join(lines[i + 1:j])) + '</pre>')
            i = j + 1
            continue
        m = re.match(r'(#{1,6})\s+(.*)', ln)
        if m:
            flush()
            n = len(m.group(1))
            out.append(f'<h{n}>{inline(m.group(2), base, known)}</h{n}>')
        elif ln.startswith('|'):
            flush()
            rows = []
            while i < len(lines) and lines[i].startswith('|'):
                if not re.match(r'^\|[\s:|-]+\|$', lines[i]):
                    rows.append([c.strip() for c in lines[i].strip('|').split('|')])
                i += 1
            out.append('<table>' + ''.join('<tr>' + ''.join(f'<td>{inline(c, base, known)}</td>' for c in r) + '</tr>' for r in rows) + '</table>')
            continue
        elif re.match(r'\s*([-*+]|\d+\.)\s+', ln):
            if para:
                out.append('<p>' + inline(' '.join(para), base, known) + '</p>')
                para = []
            kind = 'ol' if re.match(r'\s*\d+\.', ln) else 'ul'
            if lst != kind:
                if lst:
                    out.append(f'</{lst}>')
                out.append(f'<{kind}>')
                lst = kind
            out.append('<li>' + inline(re.sub(r'\s*([-*+]|\d+\.)\s+', '', ln, count=1), base, known) + '</li>')
        elif not ln.strip():
            flush()
        elif lst and ln.startswith('  '):
            out[-1] = out[-1][:-5] + ' ' + inline(ln.strip(), base, known) + '</li>'
        else:
            if lst:
                out.append(f'</{lst}>')
                lst = None
            para.append(ln.strip())
        i += 1
    flush()
    return '\n'.join(out)


# ── 페이지 ────────────────────────────────────────────────────────────

CSS = """
*{box-sizing:border-box}body{margin:0;font:15px/1.6 -apple-system,"Apple SD Gothic Neo",sans-serif;color:#1d2a33;background:#f3f6f8}
a{color:#0b6b6b}code,pre{font:13px ui-monospace,Menlo,monospace}code{background:#e8eef1;padding:1px 4px;border-radius:4px}
pre{background:#e8eef1;padding:10px;border-radius:6px;overflow:auto;white-space:pre-wrap}
header{padding:10px 20px;background:#fff;border-bottom:1px solid #d6dee3;display:flex;gap:12px;align-items:center;flex-wrap:wrap}
header .crumb{font-weight:600}header .src{margin-left:auto;font-size:13px}
.wrap{display:grid;grid-template-columns:260px minmax(0,1fr) 300px;gap:0;min-height:calc(100vh - 46px)}
nav{background:#fff;border-right:1px solid #d6dee3;padding:14px;font-size:14px}nav ul{list-style:none;padding-left:14px;margin:2px 0}
nav>ul{padding-left:0}nav li{margin:3px 0}nav .here>a{background:#0b6b6b;color:#fff;padding:1px 6px;border-radius:4px;text-decoration:none}
main{padding:20px 28px;max-width:900px}main table{border-collapse:collapse;margin:10px 0}main td{border:1px solid #d6dee3;padding:4px 8px;vertical-align:top}
aside{padding:14px;border-left:1px solid #d6dee3}.box{background:#fff;border:1px solid #c9d4da;border-radius:8px;padding:10px 12px;margin-bottom:12px;font-size:13px}
.box.local{border:1.5px dashed #c77a12}.box h3{margin:0 0 6px;font-size:14px}.box ul{margin:4px 0;padding-left:16px}
.badge{font-size:11px;padding:0 6px;border-radius:9px;margin-left:4px;white-space:nowrap}.repo{background:#dff2ec;color:#0b5b4b}.ext{background:#fbefd9;color:#8a5a00}
.warn{background:#fde4e1;border-color:#e3a39b}.num{float:right;color:#56656f}.sz{width:100%;border-collapse:collapse;margin:6px 0}.sz td{padding:2px 0;vertical-align:top;word-break:break-all}.sz td+td{text-align:right;white-space:nowrap;padding-left:8px;color:#56656f}details summary{cursor:pointer}
.wrap.no-aside{grid-template-columns:260px minmax(0,1fr)}.wrap.no-aside main{max-width:1100px}.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(340px,1fr));gap:14px}.lead{color:#56656f}
.card{background:#fff;border:1px solid #c9d4da;border-radius:10px;padding:14px 16px;font-size:14px}.card.wide{margin-bottom:22px;border-color:#0b6b6b}
.card .ct{display:flex;gap:10px;align-items:baseline;flex-wrap:wrap;margin-bottom:6px}.card .ct a{font:700 16px ui-monospace,Menlo,monospace}.card .ct span{color:#56656f;font-size:13px}
.card ul{margin:6px 0 8px;padding-left:18px}.card li{margin:3px 0}.card .loc{background:#fdf4e6;border:1.5px dashed #c77a12;color:#7a4f00;border-radius:6px;padding:4px 8px;font-size:13px;margin:6px 0}
.card .loc.g{background:#eef7f3;border:1px solid #b5dccd;color:#0b5b4b}.card .sub{display:flex;gap:6px;flex-wrap:wrap;margin:6px 0}.card details{margin-top:6px;font-size:13px;color:#56656f}
.ov{max-width:1000px}.ov ul{list-style:none;margin:0;padding-left:26px;border-left:2px solid #0b6b6b}.ov>ul{border:0;padding-left:0}
.ov li{position:relative;margin:10px 0}.ov ul ul>li::before{content:"";position:absolute;left:-26px;top:22px;width:22px;border-top:2px solid #0b6b6b}
.node{background:#fff;border:1px solid #c9d4da;border-radius:8px;padding:8px 12px;display:inline-block;min-width:420px;max-width:100%}
.node .nm{font:600 15px ui-monospace,Menlo,monospace}.node .ds{color:#56656f;font-size:13px;margin-left:8px}.node .kb{float:right;font-size:12px;color:#56656f;margin-left:12px}
.chips{margin-top:6px;display:flex;gap:6px;flex-wrap:wrap}.chip{font-size:12px;padding:1px 8px;border-radius:10px;text-decoration:none}
.chip.g{background:#dff2ec;color:#0b5b4b;border:1px solid #b5dccd}.chip.l{background:#fdf4e6;color:#8a5a00;border:1.5px dashed #c77a12}
.legend{display:flex;gap:18px;flex-wrap:wrap;font-size:13px;color:#56656f;margin:8px 0 18px}.legend span{display:inline-flex;align-items:center;gap:6px}
.ln{display:inline-block;width:26px;border-top:2px solid #0b6b6b}.ln.d{border-top:2px dashed #c77a12}
.bar{display:inline-block;height:8px;background:#0b6b6b;border-radius:4px;vertical-align:middle;margin-right:6px;opacity:.7}
nav small{color:#7a8a94}
@media(max-width:900px){.wrap{grid-template-columns:1fr}nav,aside{border:0}.node{min-width:0}}
"""


SIZES = {}  # CLAUDE.md → 매 세션 읽히는 글자 수 (build 가 채운다)


def tree_html(mds, here, known, children, node=None):
    roots = [m for m in mds if parent_of(m, mds) is None] if node is None else children.get(node, [])
    if not roots:
        return ''
    out = '<ul>' + ('<li' + (' class="here"' if here == 'index' else '') + '><a href="index.html">한눈에 보기</a></li>' if node is None else '')
    for m in roots:
        label = os.path.relpath(os.path.dirname(m), DEV)
        label = 'Developer (전역)' if label == '.' else label.split('/')[-1] if node and node != os.path.join(DEV, 'CLAUDE.md') else label
        cls = ' class="here"' if m == here else ''
        sz = f' <small>{SIZES[m] // 1000}k</small>' if m in SIZES else ''
        out += f'<li{cls}><a href="{known[m]}">{html.escape(label)}</a>{sz}{tree_html(mds, here, known, children, m)}</li>'
    out += '<li><a href="global.html">~/.claude 전역</a></li>' if node is None else ''
    return out + '</ul>'


def page(title, crumb, nav, body, aside, src=None):
    s = f'<a class="src" href="file://{html.escape(src)}">원본 파일 열기</a>' if src else ''
    return (f'<!doctype html><html lang="ko"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">'
            f'<title>{html.escape(title)}</title><style>{CSS}</style></head><body><header><span class="crumb">{crumb}</span>{s}</header>'
            f'<div class="wrap{"" if aside else " no-aside"}"><nav><b>전체 트리</b>{nav}</nav><main>{body}</main>' + (f'<aside>{aside}</aside>' if aside else '') + '</div></body></html>')


def li(p, known, badge=''):
    meta = frontmatter(p) if p.endswith('.md') else {}
    name = meta.get('name') or (os.path.basename(os.path.dirname(p)) if p.endswith('SKILL.md') else os.path.basename(p))
    desc = meta.get('description', '')[:90]
    href = known.get(p) or 'file://' + p
    return f'<li><a href="{html.escape(href)}">{html.escape(name)}</a>{badge}' + (f'<br><small>{html.escape(desc)}</small>' if desc else '') + '</li>'


def title_of(md):
    m = re.search(r'^#\s+(.+)$', read(md), re.M)
    return m.group(1).strip() if m else ''


def node_html(m, mds, children, known):
    rel = os.path.relpath(os.path.dirname(m), DEV)
    name = 'Developer/CLAUDE.md (전역)' if rel == '.' else (rel if parent_of(m, mds) == os.path.join(DEV, 'CLAUDE.md') else rel.split('/')[-1]) + '/'
    chips = [f'<a class="chip g" href="{known.get(i, "#")}">@{html.escape(os.path.basename(i))}</a>' for i in imports(m)]
    for k, items in local_stuff(os.path.dirname(m)).items():
        if k == 'settings':
            for x in items:
                ev = hook_events(x)
                chips.append(f'<span class="chip l">{os.path.basename(x)}' + (f' · 훅 {sum(len(v) for v in ev.values())}' if ev else '') + '</span>')
        else:
            chips.append(f'<a class="chip l" href="{known[m]}">{k} {len(items)}</a>')
    sz = SIZES.get(m, 0)
    bar = f'<span class="bar" style="width:{max(4, sz // 600)}px"></span>'
    out = (f'<li><div class="node"><span class="kb">{bar}매 세션 {sz:,}자</span><a class="nm" href="{known[m]}">{html.escape(name)}</a>'
           f'<span class="ds">{html.escape(title_of(m))[:60]}</span>' + (f'<div class="chips">{"".join(chips)}</div>' if chips else '') + '</div>')
    kids = children.get(m, [])
    if kids:
        out += '<ul>' + ''.join(node_html(k, mds, children, known) for k in kids) + '</ul>'
    return out + '</li>'


def summary(md):
    """CLAUDE.md 맨 위 `<!-- 지도: 줄 | 줄 | 줄 -->` — 여기서 작업하면 지켜지는 것(쉬운 말). 없으면 None."""
    m = re.search(r'<!--\s*지도:\s*(.+?)\s*-->', read(md), re.S)
    return [x.strip() for x in m.group(1).split('|') if x.strip()] if m else None


def global_hooks(root_md):
    """루트 CLAUDE.md '활성 Hooks' 절의 굵은 이름들 — 훅을 쉬운 말로."""
    t = read(root_md)
    m = re.search(r'^## 활성 Hooks.*?$(.*?)(?=^## |\Z)', t, re.M | re.S)
    return re.findall(r'^- \*\*([^*]+)\*\*', m.group(1), re.M) if m else []


KIND_KO = {'agents': '에이전트', 'skills': '스킬', 'rules': '규칙', 'hooks': '훅 스크립트', 'commands': '명령'}


def card(m, mds, children, known):
    rel = os.path.relpath(os.path.dirname(m), DEV)
    name = rel + '/'
    lines = summary(m)
    if lines:
        body = '<b>여기서 작업하면</b><ul>' + ''.join(f'<li>{inline(x, os.path.dirname(m), known)}</li>' for x in lines) + '</ul>'
    else:
        hs = re.findall(r'^##\s+(.+)$', read(m), re.M)[:6]
        body = '<b>다루는 것</b> <small>(요약 줄이 없어 소제목)</small><ul>' + ''.join(f'<li>{html.escape(h)}</li>' for h in hs) + '</ul>'
    loc = local_stuff(os.path.dirname(m))
    parts = [f'{KIND_KO.get(k, k)} {len(v)}' for k, v in loc.items() if k != 'settings']
    hooks = sum(sum(len(x) for x in hook_events(f).values()) for f in loc.get('settings', []))
    if hooks:
        parts.append(f'훅 {hooks}')
    local = (f'<div class="loc">이 폴더에서 시작(/cd)할 때만 켜짐: {" · ".join(parts)}</div>') if parts else ''
    subs = children.get(m, [])
    sub = ('<div class="sub">하위 폴더: ' + ' '.join(f'<a class="chip g" href="{known[c]}">{html.escape(os.path.basename(os.path.dirname(c)))}/</a>' for c in subs) + '</div>') if subs else ''
    imp = imports(m)
    files = ''.join(f'<li><a href="{known.get(f, "#")}">{html.escape(short(f))}</a> <small>{n:,}자</small></li>' for f, n in [(x, len(read(x))) for x in [m] + imp])
    return (f'<div class="card"><div class="ct"><a href="{known[m]}">{html.escape(name)}</a><span>{html.escape(title_of(m))[:50]}</span></div>{body}{local}{sub}'
            f'<details><summary>파일·크기</summary><ul>{files}</ul><small>여기서 시작하면 매 세션 {SIZES.get(m, 0):,}자를 읽음</small></details></div>')


def overview(mds, children, known, g):
    """첫 화면 — 어디서 작업하면 무엇이 지켜지나. 맨 위 '모든 곳에서'(전역), 아래 프로젝트 카드."""
    root_md = os.path.join(DEV, 'CLAUDE.md')
    lines = summary(root_md) or []
    hooks = global_hooks(root_md)
    repo = sum(1 for _, b in g['agents'] if b == 'repo')
    glob_html = ('<div class="card wide"><div class="ct"><a href="' + known.get(root_md, '#') + '">모든 곳에서</a><span>~/Developer/CLAUDE.md + ~/.claude — 어느 폴더에서 켜든</span></div>'
                 + ('<ul>' + ''.join(f'<li>{inline(x, DEV, known)}</li>' for x in lines) + '</ul>' if lines else '')
                 + ('<div class="loc g">항상 켜진 훅: ' + ' · '.join(html.escape(h) for h in hooks) + '</div>' if hooks else '')
                 + f'<div class="sub"><a class="chip g" href="global.html">에이전트 {len(g["agents"])} (내 것 {repo} · 외부 {len(g["agents"]) - repo})</a>'
                 f'<a class="chip g" href="global.html">스킬 {len(g["skills"])}</a><a class="chip g" href="global.html">플러그인 {len(g["plugins"])}</a>'
                 + (f'<a class="chip g" href="{known[g["memory"]]}">메모리</a>' if os.path.exists(g['memory']) else '') + '</div>'
                 + '<details><summary>파일·크기</summary><ul>' + ''.join(f'<li><a href="{known.get(f, "#")}">{html.escape(short(f))}</a> <small>{len(read(f)):,}자</small></li>' for f in [root_md] + imports(root_md))
                 + f'</ul><small>~/Developer 에서 시작하면 매 세션 {SIZES.get(root_md, 0):,}자를 읽음</small></details></div>')
    projects = [c for c in children.get(root_md, [])]
    return ('<h1>하네스 지도</h1><p class="lead">어디서 작업하면 무엇이 지켜지는지. 전역 규칙은 모든 프로젝트에 함께 붙는다. 카드 제목을 누르면 그 CLAUDE.md 원문.</p>'
            + glob_html + '<h2>프로젝트</h2><div class="grid">' + ''.join(card(c, mds, children, known) for c in projects) + '</div>')


def build(out=OUT, root=DEV):
    mds = find_claude_mds(root)
    g = global_stuff()
    children = {}
    for m in mds:
        children.setdefault(parent_of(m, mds), []).append(m)
    # 페이지를 만들 파일들 — CLAUDE.md, @가져오기, 로컬 .md, 전역 에이전트·스킬, 메모리
    known = {m: page_name(m) for m in mds}
    extra = set()
    for m in mds:
        extra.update(imports(m))
        for k, items in local_stuff(os.path.dirname(m)).items():
            extra.update(p for p in items if os.path.isfile(p) and not SENSITIVE.search(os.path.basename(p)))
    for k in ('agents', 'skills'):
        extra.update(p for p, _ in g[k])
    if os.path.exists(g['memory']):
        extra.add(g['memory'])
        extra.update(os.path.join(os.path.dirname(g['memory']), x) for x in os.listdir(os.path.dirname(g['memory'])) if x.endswith('.md'))
    for p in sorted(extra):
        known.setdefault(p, page_name(p))
    os.makedirs(out, exist_ok=True)
    for m in mds:
        SIZES[m] = sum(n for _, n in loaded(m, mds, g['memory']))
    report = []
    for m in mds:
        folder = os.path.dirname(m)
        rel = os.path.relpath(folder, root)
        crumb = ' › '.join(['<a href="index.html">전역</a>'] + [html.escape(os.path.relpath(os.path.dirname(c), root).replace('.', 'Developer', 1) if c == os.path.join(root, 'CLAUDE.md') else os.path.basename(os.path.dirname(c))) for c in chain(m, mds)])
        ld = loaded(m, mds, g['memory'])
        total = SIZES[m] = sum(n for _, n in ld)
        dups = duplicates([f for f, _ in ld])
        loc = local_stuff(folder)
        own = [f'<h3>이 폴더에 붙은 것</h3><small>이 저장소에서 세션을 시작(또는 /cd)했을 때만</small>']
        imp = imports(m)
        if imp:
            own.append('<details open><summary>@가져오기 ' + str(len(imp)) + '</summary><ul>' + ''.join(li(p, known) for p in imp) + '</ul></details>')
        for k, items in loc.items():
            if k == 'settings':
                for s in items:
                    ev = hook_events(s)
                    own.append(f'<div><a href="file://{html.escape(s)}">{os.path.basename(s)}</a>' + (f' — 훅 {sum(len(v) for v in ev.values())}' if ev else '') + '</div>')
                continue
            own.append(f'<details{" open" if len(items) <= 6 else ""}><summary>{k}/ <span class="num">{len(items)}개</span></summary><ul>' + ''.join(li(p, known) for p in items) + '</ul></details>')
        if len(own) == 1:
            own.append('<div><small>없음 — 위에서 물려받는 것만</small></div>')
        up = ['<h3>위에서 물려받는 것</h3>'] + [f'<div><a href="{known[c]}">{html.escape(short(c))}</a></div>' for c in chain(m, mds)[:-1]]
        up.append('<div><a href="global.html">~/.claude 전역</a> — 에이전트·스킬·훅·메모리</div>')
        size = ('<div class="box"><h3>매 세션 읽히는 양</h3><small>여기서 시작하면 자동으로 붙는 것</small><table class="sz">'
                + ''.join(f'<tr><td>{html.escape(short(f))}</td><td>{n:,}자</td></tr>' for f, n in ld) + f'</table><b>합계 {total:,}자</b></div>')
        warn = ''
        if dups:
            warn = ('<div class="box warn"><h3>같은 문장이 여러 층에 ' + str(len(dups)) + '개</h3><ul>'
                    + ''.join(f'<li>{html.escape(s[:80])}…<br><small>{", ".join(html.escape(short(f)) for f in sorted(set(fs)))}</small></li>' for s, fs in dups[:8]) + '</ul></div>')
        aside = size + warn + '<div class="box local">' + ''.join(own) + '</div><div class="box">' + ''.join(up) + '</div>'
        body = md_to_html(read(m), folder, known)
        with open(os.path.join(out, known[m]), 'w', encoding='utf-8') as f:
            f.write(page(rel if rel != '.' else 'Developer', crumb, tree_html(mds, m, known, children), body, aside, m))
        report.append((rel, len(read(m)), total, len(dups)))
    # 전역 페이지
    gl = ['<h1>~/.claude 전역</h1><p>어느 폴더에서 Claude 를 켜든 붙는다. <span class="badge repo">저장소</span> = 실체가 '
          f'<a href="{known.get(os.path.join(root, "personal/settings/CLAUDE.md"), "#")}">personal/settings</a> 저장소(심링크) · '
          '<span class="badge ext">외부 설치</span> = 저장소 밖 실물(플러그인·CCGS·npx skills 등).</p>']
    if g['drift']:
        gl.append('<div class="box warn">settings.json 이 심링크가 아니라 실제 파일입니다 — 저장소에 없는 변경이 있을 수 있으니 내용부터 확인.</div>')
    own_h = {e: [c for c in cs if 'peon-ping' not in c] for e, cs in g['hooks'].items()}
    peon = [e for e, cs in g['hooks'].items() if any('peon-ping' in c for c in cs)]
    gl.append('<h2>훅 (settings.json)</h2><table>' + ''.join(f'<tr><td>{html.escape(e)}</td><td>' + '<br>'.join(f'<code>{html.escape(short(c))[:110]}</code>' for c in cs) + '</td></tr>' for e, cs in own_h.items() if cs) + '</table>')
    if peon:
        gl.append(f'<p><small>그 밖에 peon-ping 소리 훅(이 맥 전용, 저장소에 안 올림)이 이벤트 {len(peon)}개에 걸려 있다: {html.escape(", ".join(peon))}</small></p>')
    gl.append('<h2>켜진 플러그인 ' + str(len(g['plugins'])) + '</h2><ul>' + ''.join(f'<li>{html.escape(p)}</li>' for p in g['plugins']) + '</ul>')
    for k, ko in (('agents', '에이전트'), ('skills', '스킬')):
        items = g[k]
        gl.append(f'<h2>{ko} {len(items)}</h2><ul>' + ''.join(li(p, known, f'<span class="badge {b}">{"저장소" if b == "repo" else "외부 설치"}</span>') for p, b in items) + '</ul>')
    if os.path.exists(g['memory']):
        gl.append(f'<h2>메모리</h2><p><a href="{known[g["memory"]]}">MEMORY.md</a> — 매 세션 붙는 목차 ({len(read(g["memory"])):,}자)</p>')
    with open(os.path.join(out, 'global.html'), 'w', encoding='utf-8') as f:
        f.write(page('~/.claude 전역', '전역 › ~/.claude', tree_html(mds, None, known, children), ''.join(gl), '', g['settings']))
    with open(os.path.join(out, 'index.html'), 'w', encoding='utf-8') as f:
        f.write(page('하네스 지도', '<a href="index.html">전역</a> › 한눈에 보기', tree_html(mds, 'index', known, children), overview(mds, children, known, g), '', None))
    # 그 밖의 .md 페이지
    for p, name in known.items():
        if p in mds or not os.path.isfile(p):
            continue
        t = read(p)
        body = md_to_html(re.sub(r'^---\n.*?\n---\n', '', t, flags=re.S), os.path.dirname(p), known) if p.endswith('.md') else '<pre>' + html.escape(t) + '</pre>'
        with open(os.path.join(out, name), 'w', encoding='utf-8') as f:
            f.write(page(os.path.basename(p), html.escape(short(p)), tree_html(mds, None, known, children), body, f'<div class="box">{len(t):,}자</div>', p))
    return report


def selftest():
    import tempfile
    global DEV, CLAUDE
    d0, c0 = DEV, CLAUDE
    t = tempfile.mkdtemp()
    try:
        DEV, CLAUDE = os.path.join(t, 'Developer'), os.path.join(t, '.claude')
        os.makedirs(os.path.join(DEV, 'rules'))
        os.makedirs(os.path.join(DEV, 'proj/sub'))
        os.makedirs(os.path.join(DEV, 'proj/.claude/rules'))
        os.makedirs(os.path.join(CLAUDE, 'agents'))
        same = '이 문장은 두 층에 똑같이 적혀 있어서 경고가 떠야 하는 아주 긴 문장입니다.'
        open(os.path.join(DEV, 'CLAUDE.md'), 'w').write(f'# 루트\n@rules/a.md\n- {same}\n- 프로젝트는 `proj/CLAUDE.md`\n')
        open(os.path.join(DEV, 'rules/a.md'), 'w').write('규칙 A\n')
        open(os.path.join(DEV, 'proj/CLAUDE.md'), 'w').write(f'<!-- 지도: 요약 하나 | 요약 둘 -->\n# 프로젝트\n{same}\n')
        open(os.path.join(DEV, 'proj/sub/CLAUDE.md'), 'w').write('# 하위\n@~/.ssh/config\n@../.claude/x.env\n[a](https://e.x/"onmouseover=1)\n')
        open(os.path.join(DEV, 'proj/.claude/rules/r.md'), 'w').write('로컬 규칙\n')
        open(os.path.join(DEV, 'proj/.claude/.env'), 'w').write('X=1\n')
        open(os.path.join(CLAUDE, 'agents/a.md'), 'w').write('---\nname: a\ndescription: 시험 에이전트\n---\n본문\n')
        open(os.path.join(CLAUDE, 'settings.json'), 'w').write('{"hooks":{"Stop":[{"hooks":[{"command":"x.sh"}]}]}}')
        mds = find_claude_mds(DEV)
        sub = os.path.join(DEV, 'proj/sub/CLAUDE.md')
        assert len(mds) == 3 and parent_of(sub, mds) == os.path.join(DEV, 'proj/CLAUDE.md')
        assert chain(sub, mds) == [os.path.join(DEV, 'CLAUDE.md'), os.path.join(DEV, 'proj/CLAUDE.md'), sub]
        assert imports(os.path.join(DEV, 'CLAUDE.md')) == [os.path.join(DEV, 'rules/a.md')]
        os.makedirs(os.path.join(t, '.ssh'), exist_ok=True)
        open(os.path.join(DEV, 'proj/.claude/x.env'), 'w').write('X=1\n')
        assert imports(sub) == []  # 트리 밖·민감 파일 @가져오기는 빠진다
        assert '<a ' not in inline('[a](https://e.x/"onmouseover=1)', DEV, {})  # 따옴표 든 주소는 링크로 만들지 않는다
        assert inline('[ok](https://e.x/a?b=1&c=2)', DEV, {}) == '<a href="https://e.x/a?b=1&amp;c=2">ok</a>'
        assert [os.path.basename(f) for f, _ in loaded(sub, mds, '/nope')] == ['CLAUDE.md', 'a.md', 'CLAUDE.md', 'CLAUDE.md']
        assert duplicates([os.path.join(DEV, 'CLAUDE.md'), os.path.join(DEV, 'proj/CLAUDE.md')])[0][0] == same
        out = os.path.join(t, 'out')
        rep = build(out, DEV)
        idx = read(os.path.join(out, page_name(os.path.join(DEV, 'CLAUDE.md'))))
        ov = read(os.path.join(out, 'index.html'))
        assert '하네스 지도' in ov and '규칙 1' in ov and 'a.md' in ov and '매 세션' in ov and '요약 하나' in ov  # 카드: 요약 줄·로컬·가져오기·크기
        assert 'href="' + page_name(os.path.join(DEV, 'proj/CLAUDE.md')) in idx  # 본문 경로가 그 페이지 링크로
        assert '같은 문장이 여러 층에' not in idx and 'global.html' in idx  # 루트만 읽는 세션엔 중복 없음
        proj = read(os.path.join(out, page_name(os.path.join(DEV, 'proj/CLAUDE.md'))))
        assert '같은 문장이 여러 층에' in proj  # proj 에서 시작하면 두 층이 같이 붙는다
        assert 'rules/' in proj and 'r.md' in proj and '.env' not in proj  # 로컬 규칙은 보이고 민감 파일은 안 보인다
        assert '시험 에이전트' in read(os.path.join(out, 'global.html')) and 'Stop' in read(os.path.join(out, 'global.html'))
        assert {r[0] for r in rep} == {'.', 'proj', 'proj/sub'}
    finally:
        DEV, CLAUDE = d0, c0
    print('harness_map selftest ok')


if __name__ == '__main__':
    if '--selftest' in sys.argv:
        selftest()
        sys.exit()
    rep = build()
    print(f'{OUT}/index.html')
    print(f'{"폴더":40s} {"자기 CLAUDE.md":>14s} {"매 세션 읽힘":>12s} {"중복":>4s}')
    for rel, own, total, dup in rep:
        print(f'{rel:40s} {own:>14,} {total:>12,} {dup:>4}')
