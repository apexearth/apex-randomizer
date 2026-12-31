"""Run one isolated game of BAR with chosen lobby settings.

play.py NAME [--lua FILE ...] [--opt k=v ...] [--widget FILE ...] [--ai BARb:stable] [--sides Armada,Cortex]
        [--minutes N] [--speed N] [--map NAME] [--seed N] [--window] [--timeout SECONDS]
Each --lua goes in its own tweakdefs slot. The log is .run/NAME/infolog.txt.
"""
import argparse, base64, json, os, re, shutil, subprocess, sys, time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BAR = Path(os.environ.get("BAR_ROOT", Path.home() / "AppData/Local/Programs/Beyond-All-Reason"))
DATA = BAR / "data"
SLOT_LIMIT = 16384


PORT = 8677


def engine_dir():
    want = os.environ.get("BAR_ENGINE")
    dirs = sorted(d for d in (DATA / "engine").iterdir() if (d / "spring-headless.exe").exists() and "gate" not in d.name)
    return DATA / "engine" / want if want else dirs[-1]


def engines_running():
    out = subprocess.run(["tasklist", "/FO", "CSV", "/NH"], capture_output=True, text=True).stdout.lower()
    return out.count('"spring-headless.exe"'), out.count('"spring.exe"')


def slots(files):
    opts = {}
    for i, f in enumerate(files):
        code = base64.urlsafe_b64encode(Path(f).read_bytes()).decode().rstrip("=")
        assert len(code) < SLOT_LIMIT, f"{f}: {len(code)} characters, over the lobby limit"
        opts["tweakdefs" + (str(i) if i else "")] = code
    return opts


def script(a, opts):
    names = [x.split(":") for x in a.ai]
    sides = a.sides.split(",")
    s = ["[GAME]", "{", f"MapName={a.map};", "GameType=Beyond All Reason $VERSION;", "StartPosType=2;", "GameStartDelay=0;", "IsHost=1;",
         "HostIP=127.0.0.1;", f"HostPort={PORT if a.peer else 0};", f"NumPlayers={1 + a.peer};", f"NumUsers={1 + a.peer};", "MyPlayerName=Tester;", f"RecordDemo={int(a.demo)};"]
    if a.seed:
        s.append(f"FixedRNGSeed={a.seed};")
    s.append("[PLAYER0]{Name=Tester;Spectator=1;}")
    if a.peer:
        s.append("[PLAYER1]{Name=Friend;Spectator=1;}")
    for i, (n, v) in enumerate(names):
        l, r = (0.0, 0.3) if i % 2 == 0 else (0.7, 1.0)
        s += [f"[AI{i}]{{Name=AI{i};ShortName={n};Version={v};Team={i};Host=0;}}",
              f"[TEAM{i}]{{TeamLeader=0;AllyTeam={i};Side={sides[i % len(sides)]};Handicap=0;RgbColor={0.9 - 0.7 * (i % 2)} 0.3 {0.2 + 0.7 * (i % 2)};}}",
              f"[ALLYTEAM{i}]{{NumAllies=0;StartRectLeft={l};StartRectRight={r};StartRectTop=0;StartRectBottom=1;}}"]
    o = {"minspeed": a.speed, "maxspeed": a.speed, "dev_stats": 1, "dev_combatlog": 1, **opts}
    s.append("[MODOPTIONS]{" + "".join(f"{k}={v};" for k, v in o.items()) + "}")
    s.append("}")
    return "\n".join(s)

BARAI = ROOT.parent / "bar-ai"


def keep(w, a, code):
    """A copy with the result file GameView lists finished games by."""
    text = (w / "infolog.txt").read_text(encoding="utf-8", errors="replace")
    frames = max([int(x) for x in re.findall(r"\]\[f=(\d+)\]", text)] or [0])
    d = Path(a.keep) / time.strftime(f"{a.name}-%m%d-%H%M")
    d.mkdir(parents=True)
    for f in [w / "infolog.txt", w / "script.txt", *w.glob("AI/Skirmish/*/*/apex-t*.log")]:
        if not f.name.endswith(".prev.log"):
            shutil.copy2(f, d)
    sys.path.insert(0, str(BARAI / "tools"))
    import apexlog  # unit positions are written to a file of their own
    apexlog.merge_into(str(d / "infolog.txt"), [str(w / "barai-gadgets.log")])
    teams = [{"team": i, "shortName": x.partition(":")[0], "version": x.partition(":")[2]} for i, x in enumerate(a.ai)]
    (d / "result.json").write_text(json.dumps({"map": a.map, "seed": a.seed, "sides": a.sides.split(","), "teams": teams, "result": {
        "winners": [], "reason": "timelimit",
        "game_frames": frames, "game_minutes": round(frames / 1800, 1), "crashed": code not in (0, "timeout"), "valid": True}}, indent=1))
    print("kept in", d)


def main():
    p = argparse.ArgumentParser()
    p.add_argument("name"); p.add_argument("--lua", nargs="*", default=[]); p.add_argument("--opt", nargs="*", default=[])
    p.add_argument("--widget", nargs="*", default=[]); p.add_argument("--ai", nargs="*", default=["NullAI:0.1", "NullAI:0.1"])
    p.add_argument("--sides", default="Armada,Cortex"); p.add_argument("--speed", type=int, default=200)
    p.add_argument("--map", default="Comet Catcher Remake 1.8"); p.add_argument("--seed", type=int, default=0)
    p.add_argument("--window", action="store_true"); p.add_argument("--timeout", type=int, default=240)
    p.add_argument("--demo", action="store_true"); p.add_argument("--env", nargs="*", default=[])
    p.add_argument("--peer", action="store_true", help="a second connected player, log in .run/NAME-peer")
    p.add_argument("--keep", default="", help="folder GameView watches: the finished game is copied there. AI games go to bar-ai/matches/shuffled-labs")
    a = p.parse_args()
    if not a.keep and not a.peer and any(not x.startswith("NullAI") for x in a.ai) and BARAI.is_dir():
        a.keep = str(BARAI / "matches/shuffled-labs")
    a.peer = int(a.peer)
    head, live = engines_running()
    if head >= 6 or (live and head >= 2):
        sys.exit(f"too many engines already running: {head} headless, {live} with a window")
    w = ROOT / ".run" / a.name
    for d in ("LuaUI", "demos"):
        shutil.rmtree(w / d, ignore_errors=True)
    (w / "LuaUI/Widgets").mkdir(parents=True, exist_ok=True)
    for f in a.widget:
        shutil.copy(f, w / "LuaUI/Widgets")
    opts = slots(a.lua); opts.update(x.split("=", 1) for x in a.opt)
    (w / "script.txt").write_text(script(a, opts), encoding="utf-8")
    (w / "run.cfg").write_text("LinkIncomingSustainedBandwidth=0\nLinkIncomingPeakBandwidth=0\nLinkIncomingMaxPacketRate=0\nLinkIncomingMaxWaitingPackets=100000\nUseBinaryDemo=0\nLogFlushLevel=0\nRotateLogFiles=0\n" + ("Fullscreen=0\nXResolutionWindowed=1600\nYResolutionWindowed=900\n" if a.window else ""), encoding="utf-8")
    e = engine_dir(); t = time.time()
    cmd = [str(e / ("spring.exe" if a.window else "spring-headless.exe")), "--write-dir", str(w), "--config", str(w / "run.cfg"), str(w / "script.txt")]
    if a.peer:
        q = w.parent / (a.name + "-peer")
        shutil.rmtree(q / "LuaUI", ignore_errors=True)
        shutil.copytree(w / "LuaUI", q / "LuaUI")
        shutil.copy(w / "run.cfg", q / "run.cfg")
        (q / "script.txt").write_text(f"[GAME]{{HostIP=127.0.0.1;HostPort={PORT};IsHost=0;MyPlayerName=Friend;}}", encoding="utf-8")
        peer = subprocess.Popen([str(e / "spring-headless.exe"), "--write-dir", str(q), "--config", str(q / "run.cfg"), str(q / "script.txt")],
                                env={**os.environ, "SPRING_DATADIR": str(DATA)}, cwd=e, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        r = subprocess.run(cmd, env={**os.environ, "SPRING_DATADIR": str(DATA)}, cwd=e, capture_output=True, text=True, errors="replace", timeout=a.timeout)
        code = r.returncode
        (w / "stdout.txt").write_text(r.stdout + r.stderr, encoding="utf-8")
    except subprocess.TimeoutExpired:
        code = "timeout"
    if a.peer:
        try:
            peer.wait(20)
        except subprocess.TimeoutExpired:
            peer.kill()
    print(f"{a.name}: exit {code}, {time.time() - t:.0f} s, {e.name}, log {w / 'infolog.txt'}")
    log = (w / "infolog.txt").read_text(encoding="utf-8", errors="replace")
    for x in sorted(set(re.findall(r"^\[t=[^\]]*\]\[f=[^\]]*\] ((?:Error in|\[?[Ee]rror exec|.*LuaRules.*rror).*)", log, re.M))):
        if "CreateShader" not in x:  # no screen when headless
            print("  LUA ERROR", x[:220])
    if a.keep:
        keep(w, a, code)


if __name__ == "__main__":
    main()
