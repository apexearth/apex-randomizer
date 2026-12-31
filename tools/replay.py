"""Play saved games again without a screen and count what every unit did. Usage: replay.py [--timeout S] DEMO [DEMO ...]
A demo is a file name in the game's demos folder, or a path. Logs go to .run/replay-N/infolog.txt (test/fights.lua)."""
import os, shutil, subprocess, sys, time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import play

args = [a for a in sys.argv[1:] if a != "--gently"]
wait = 600
if args[:1] == ["--timeout"]:
    wait, args = int(args[1]), args[2:]
BELOW_NORMAL = 0x4000 if "--gently" in sys.argv else 0
jobs = []
for i, d in enumerate(args):
    src = Path(d) if Path(d).exists() else play.DATA / "demos" / d
    w = play.ROOT / ".run" / f"replay-{i}"
    shutil.rmtree(w / "LuaUI", ignore_errors=True)
    (w / "LuaUI/Widgets").mkdir(parents=True, exist_ok=True)
    for t in ("fights", "vanish"):
        shutil.copy(play.ROOT / f"test/{t}.lua", w / "LuaUI/Widgets")
    shutil.copy(src, w / "game.sdfz")
    (w / "run.cfg").write_text("LogFlushLevel=0\nSpeedControl=1\n", encoding="utf-8")
    engine = next((e for e in (play.DATA / "engine").iterdir() if e.name.lower().endswith(src.stem.split("_")[-1])), play.engine_dir())
    p = subprocess.Popen([str(engine / "spring-headless.exe"), "--write-dir", str(w), "--config", str(w / "run.cfg"), str(w / "game.sdfz")],
                         env={**os.environ, "SPRING_DATADIR": str(play.DATA)}, cwd=engine, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, creationflags=BELOW_NORMAL)
    jobs.append((p, w, src.name))
end = time.time() + wait
for p, w, name in jobs:
    try:
        p.wait(max(1, end - time.time()))
    except subprocess.TimeoutExpired:
        p.kill()
        print("stopped early:", end=" ")
    print(name, "->", w / "infolog.txt")
