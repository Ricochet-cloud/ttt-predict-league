"""League manager: a small local web dashboard for the CPU vs CPU league.

Start/stop the overnight (fast) runner and the watch mode with buttons, and see progress, recent matches,
side / character / team win rates on one page. Standard library only.

Usage (from the 철권태그 folder):
    python .\\mame0289\\lua\\cpuai\\league_manager.py            # opens http://127.0.0.1:8765
    python .\\mame0289\\lua\\cpuai\\league_manager.py --port 9000 --no-browser
Only listens on 127.0.0.1. Stopping is graceful: it creates lua/cpuai/data/STOP, which run_league.ps1 watches.
"""
import argparse, csv, ctypes, glob, json, os, subprocess, sys, threading, time, webbrowser
from collections import defaultdict
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse, parse_qs

HERE = os.path.dirname(os.path.abspath(__file__))           # ...\mame0289\lua\cpuai
ROOT = os.path.dirname(os.path.dirname(HERE))                # ...\mame0289
DATA = os.path.join(HERE, "data")
RUNNER = os.path.join(HERE, "run_league.ps1")
LEVELS = ["EASY", "MEDIUM", "HARD", "VERY HARD", "ULTRA HARD", "ULTRA HARD1", "ULTRA HARD2", "SUPER HARD", "EX SUPER HARD"]


def pid_alive(pid):
    if sys.platform != "win32":
        try:
            os.kill(pid, 0); return True
        except OSError:
            return False
    h = ctypes.windll.kernel32.OpenProcess(0x1000, False, pid)    # PROCESS_QUERY_LIMITED_INFORMATION
    if not h:
        return False
    code = ctypes.c_ulong()
    ctypes.windll.kernel32.GetExitCodeProcess(h, ctypes.byref(code))
    ctypes.windll.kernel32.CloseHandle(h)
    return code.value == 259                                         # STILL_ACTIVE


def runs():
    out = {}
    for f in glob.glob(os.path.join(DATA, "running_*.json")):
        try:
            with open(f, encoding="utf-8-sig") as fh:
                r = json.load(fh)
        except (OSError, ValueError):
            continue
        if pid_alive(int(r.get("pid", 0))):
            out[r["mode"]] = r
    return out


def read_rows():
    rows = []
    for f in sorted(glob.glob(os.path.join(DATA, "results_*.csv"))):
        if "_old_" in f:
            continue
        inst = os.path.basename(f)[len("results_"):-4]
        with open(f, newline="", encoding="utf-8") as fh:
            for r in csv.DictReader(fh):
                if r.get("winner"):
                    r["instance"] = inst
                    rows.append(r)
    rows.sort(key=lambda r: r["time"])
    return rows


def stats(rows, min_team_games):
    n = len(rows)
    side = defaultdict(int)
    char = defaultdict(lambda: [0, 0])
    team = defaultdict(lambda: [0, 0])
    for r in rows:
        side[r["winner"]] += 1
        for s, a, b in (("P1", r["p1_lead"], r["p1_partner"]), ("P2", r["p2_lead"], r["p2_partner"])):
            won = r["winner"] == s
            for c in {a, b}:
                char[c][1] += 1; char[c][0] += won
            k = " + ".join(sorted((a, b)))
            team[k][1] += 1; team[k][0] += won
    chars = sorted(({"name": c, "wins": w, "games": g, "rate": w / g} for c, (w, g) in char.items()),
                   key=lambda x: (-x["rate"], -x["games"]))
    teams = sorted(({"name": k, "wins": w, "games": g, "rate": w / g} for k, (w, g) in team.items() if g >= min_team_games),
                   key=lambda x: (-x["rate"], -x["games"]))
    return {"matches": n, "p1": side["P1"], "p2": side["P2"], "draw": side["DRAW"], "chars": chars, "teams": teams}


def status(query):
    rows = read_rows()
    levels = sorted({r.get("level", "") for r in rows})
    lv = query.get("level", ["8"])[0]
    sel = rows if lv == "all" else [r for r in rows if r.get("level", "") == lv]
    mt = int(query.get("min_team", ["3"])[0] or 3)
    per = defaultdict(int)
    for r in rows:
        per[r["instance"]] += 1
    return {
        "runs": runs(),
        "stop_pending": os.path.exists(os.path.join(DATA, "STOP")),
        "total": len(rows), "per_instance": per, "levels": levels, "level": lv,
        "level_names": LEVELS,
        "recent": rows[-15:][::-1],
        "stats": stats(sel, mt),
        "now": time.strftime("%Y-%m-%d %H:%M:%S"),
    }


def start(mode, instances, hours, level):
    if mode in runs():
        return {"ok": False, "error": f"{mode} 모드가 이미 돌고 있어요"}
    os.makedirs(DATA, exist_ok=True)
    try:
        os.remove(os.path.join(DATA, "STOP"))
    except FileNotFoundError:
        pass
    args = ["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", RUNNER,
            "-Hours", str(hours), "-Level", str(level)]
    args += ["-Watch"] if mode == "watch" else ["-Instances", str(instances)]
    log = open(os.path.join(DATA, f"manager_{mode}.log"), "w", encoding="utf-8")
    flags = 0x08000000 if sys.platform == "win32" else 0           # CREATE_NO_WINDOW (MAME's own window still shows)
    subprocess.Popen(args, cwd=ROOT, stdout=log, stderr=subprocess.STDOUT, creationflags=flags)
    for _ in range(40):                                              # wait until the runner announces itself
        if mode in runs():
            return {"ok": True}
        time.sleep(0.25)
    return {"ok": True, "note": "시작 신호를 보냈어요 (상태 표시는 몇 초 뒤에 떠요)"}


def stop():
    os.makedirs(DATA, exist_ok=True)
    open(os.path.join(DATA, "STOP"), "w").close()
    return {"ok": True}


PAGE = r"""<!DOCTYPE html>
<html lang="ko"><head><meta charset="utf-8"><title>TTT 리그 관리</title>
<style>
 body{font-family:"Malgun Gothic",sans-serif;margin:0;background:#15171c;color:#e6e6e6}
 header{padding:14px 22px;background:#1f2229;border-bottom:1px solid #333;display:flex;gap:16px;align-items:baseline}
 h1{font-size:20px;margin:0} h2{font-size:15px;margin:0 0 10px;color:#9fb3c8}
 main{display:grid;grid-template-columns:repeat(auto-fit,minmax(360px,1fr));gap:16px;padding:16px 22px}
 section{background:#1f2229;border:1px solid #30343d;border-radius:8px;padding:14px}
 table{border-collapse:collapse;width:100%;font-size:13px} td,th{padding:4px 6px;border-bottom:1px solid #2c3038;text-align:left}
 th{color:#9fb3c8;font-weight:normal} td.n{text-align:right;font-variant-numeric:tabular-nums}
 .bar{height:8px;background:#4c8bf5;border-radius:4px} .big{font-size:28px;font-weight:bold}
 button{background:#4c8bf5;color:#fff;border:0;border-radius:6px;padding:7px 14px;font-size:14px;cursor:pointer}
 button.stop{background:#d9534f} button:disabled{opacity:.4;cursor:default}
 input,select{background:#15171c;color:#e6e6e6;border:1px solid #444;border-radius:4px;padding:4px;width:60px}
 .row{display:flex;gap:8px;align-items:center;margin:8px 0;flex-wrap:wrap} .muted{color:#888;font-size:12px}
 .on{color:#5cd68a} .off{color:#888} .scroll{max-height:420px;overflow:auto}
</style></head><body>
<header><h1>철권태그 CPU 리그 관리</h1><span class="muted" id="now"></span></header>
<main>
<section><h2>실행</h2>
 <div class="row"><b>고속 (밤새 돌리기)</b> <span id="fastState"></span></div>
 <div class="row">MAME <input id="inst" type="number" min="1" max="8" value="2">개
   시간 <input id="hours" type="number" min="0.1" step="0.5" value="8">
   <button id="startFast">시작</button></div>
 <div class="row"><b>보기 모드 (창, 정상 속도)</b> <span id="watchState"></span></div>
 <div class="row">시간 <input id="whours" type="number" min="0.1" step="0.5" value="2"> <button id="startWatch">시작</button></div>
 <div class="row">CPU 난이도 <select id="level"></select></div>
 <div class="row"><button class="stop" id="stopAll">모두 중지</button> <span class="muted" id="msg"></span></div>
 <p class="muted">중지는 지금 하던 경기를 끊고 MAME를 닫아요. 끝난 경기 결과는 남아요.</p>
</section>
<section><h2>진행</h2>
 <div class="big" id="total">-</div><div class="muted">기록된 경기 (전체)</div>
 <table id="perInst"></table>
 <h2 style="margin-top:14px">최근 경기</h2><div class="scroll"><table id="recent"></table></div>
</section>
<section><h2>승률 <select id="lvFilter" style="width:auto"></select></h2>
 <div id="side"></div>
 <h2 style="margin-top:12px">캐릭터별 (선봉·후발 합산)</h2><div class="scroll"><table id="chars"></table></div>
</section>
<section><h2>팀별 <span class="muted">최소 <input id="minTeam" type="number" min="1" value="3">경기</span></h2>
 <div class="scroll"><table id="teams"></table></div>
</section>
</main>
<script>
const $ = id => document.getElementById(id);
const pct = x => (x * 100).toFixed(1) + "%";
function cell(tr, text, cls) { const td = document.createElement("td"); td.textContent = text; if (cls) td.className = cls; tr.appendChild(td); return td; }
function head(t, names) { const tr = document.createElement("tr"); for (const n of names) { const th = document.createElement("th"); th.textContent = n; tr.appendChild(th); } t.appendChild(tr); }
function rateTable(t, list) {
  t.innerHTML = ""; head(t, ["", "승", "경기", "승률", ""]);
  for (const x of list) { const tr = document.createElement("tr"); cell(tr, x.name); cell(tr, x.wins, "n"); cell(tr, x.games, "n"); cell(tr, pct(x.rate), "n");
    const b = document.createElement("div"); b.className = "bar"; b.style.width = Math.round(x.rate * 100) + "px"; cell(tr, "").appendChild(b); t.appendChild(tr); }
}
let levelsFilled = false;
async function refresh() {
  const q = new URLSearchParams({ level: $("lvFilter").value || "8", min_team: $("minTeam").value || "3" });
  const s = await (await fetch("/api/status?" + q)).json();
  $("now").textContent = "갱신 " + s.now;
  if (!levelsFilled) {
    s.level_names.forEach((n, i) => { const o = new Option(i + " " + n, i); $("level").add(o); });
    $("level").value = "8";
    $("lvFilter").add(new Option("전체 난이도", "all"));
    s.level_names.forEach((n, i) => $("lvFilter").add(new Option(i + " " + n, String(i))));
    $("lvFilter").value = "8"; levelsFilled = true;
  }
  for (const m of ["fast", "watch"]) {
    const r = s.runs[m], el = $(m + "State");
    el.className = r ? "on" : "off";
    el.textContent = r ? `● 실행 중 (${r.mode === "fast" ? r.instances + "개, " : ""}${r.deadline.replace("T", " ")}까지, 난이도 ${r.level})` : "○ 멈춤";
  }
  $("startFast").disabled = !!s.runs.fast; $("startWatch").disabled = !!s.runs.watch;
  $("stopAll").disabled = !s.runs.fast && !s.runs.watch;
  if (s.stop_pending && (s.runs.fast || s.runs.watch)) $("msg").textContent = "중지하는 중...";
  $("total").textContent = s.total;
  const pi = $("perInst"); pi.innerHTML = "";
  for (const [k, v] of Object.entries(s.per_instance)) { const tr = document.createElement("tr"); cell(tr, k); cell(tr, v + "경기", "n"); pi.appendChild(tr); }
  const rc = $("recent"); rc.innerHTML = ""; head(rc, ["시간", "P1", "P2", "승자", "스코어"]);
  for (const r of s.recent) { const tr = document.createElement("tr"); cell(tr, r.time.slice(5, 16)); cell(tr, r.p1_lead + " + " + r.p1_partner);
    cell(tr, r.p2_lead + " + " + r.p2_partner); cell(tr, r.winner); cell(tr, r.p1_rounds + "-" + r.p2_rounds, "n"); rc.appendChild(tr); }
  const st = s.stats;
  $("side").textContent = st.matches ? `${st.matches}경기 · 1P ${st.p1}승 (${pct(st.p1 / st.matches)}) · 2P ${st.p2}승 (${pct(st.p2 / st.matches)})` : "아직 결과가 없어요";
  rateTable($("chars"), st.chars); rateTable($("teams"), st.teams);
}
async function post(url, body) {
  $("msg").textContent = "";
  const r = await (await fetch(url, { method: "POST", headers: { "Content-Type": "application/json", "X-League": "1" }, body: JSON.stringify(body || {}) })).json();
  $("msg").textContent = r.error || r.note || ""; refresh();
}
$("startFast").onclick = () => post("/api/start", { mode: "fast", instances: +$("inst").value, hours: +$("hours").value, level: $("level").value });
$("startWatch").onclick = () => post("/api/start", { mode: "watch", hours: +$("whours").value, level: $("level").value });
$("stopAll").onclick = () => { if (confirm("돌고 있는 리그를 모두 멈출까요?")) post("/api/stop"); };
$("lvFilter").onchange = refresh; $("minTeam").onchange = refresh;
refresh(); setInterval(refresh, 10000);
</script></body></html>"""


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def send(self, code, body, ctype="application/json; charset=utf-8"):
        data = body.encode("utf-8") if isinstance(body, str) else body
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        u = urlparse(self.path)
        if u.path == "/":
            self.send(200, PAGE, "text/html; charset=utf-8")
        elif u.path == "/api/status":
            self.send(200, json.dumps(status(parse_qs(u.query)), ensure_ascii=False))
        else:
            self.send(404, "{}")

    def do_POST(self):
        # the custom header can't be sent cross-site without a CORS preflight, which this server never allows
        if self.headers.get("X-League") != "1":
            return self.send(403, "{}")
        n = int(self.headers.get("Content-Length") or 0)
        try:
            body = json.loads(self.rfile.read(n) or b"{}")
        except ValueError:
            return self.send(400, "{}")
        path = urlparse(self.path).path
        if path == "/api/start":
            mode = body.get("mode")
            if mode not in ("fast", "watch"):
                return self.send(400, "{}")
            try:
                inst = max(1, min(8, int(body.get("instances", 2))))
                hours = max(0.05, min(72.0, float(body.get("hours", 8))))
                level = body.get("level", "8")
                level = "keep" if level == "keep" else str(max(0, min(8, int(level))))
            except (TypeError, ValueError):
                return self.send(400, "{}")
            res = start(mode, inst, hours, level)
        elif path == "/api/stop":
            res = stop()
        else:
            return self.send(404, "{}")
        self.send(200, json.dumps(res, ensure_ascii=False))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", type=int, default=8765)
    ap.add_argument("--no-browser", action="store_true")
    a = ap.parse_args()
    srv = ThreadingHTTPServer(("127.0.0.1", a.port), Handler)
    url = f"http://127.0.0.1:{a.port}/"
    print(f"League manager: {url}  (Ctrl+C to quit; running leagues keep going)")
    if not a.no_browser:
        threading.Timer(0.5, webbrowser.open, (url,)).start()
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
