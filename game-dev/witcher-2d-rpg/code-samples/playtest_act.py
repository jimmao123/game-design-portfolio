"""Drive a running White Wolf player started with -playtestBridge <dir>.
usage: python act.py <dir> "press E; hold W 1.5; wait 2"
Prints the on-screen text and the screenshot path of the result."""
import os, sys, time
d, cmds = sys.argv[1], " ".join(sys.argv[2:])
ready = os.path.join(d, "ready.txt")
def seq():
    try: return open(ready).read().strip()
    except OSError: return None
before = seq()
tmp = os.path.join(d, "cmd.tmp")
with open(tmp, "w", encoding="utf-8") as f: f.write(cmds)
os.replace(tmp, os.path.join(d, "cmd.txt"))
if cmds.strip().lower().endswith("quit"):
    print("quit sent"); sys.exit(0)
t0 = time.time()
while time.time() - t0 < 180:
    s = seq()
    if s is not None and s != before: break
    time.sleep(0.2)
else:
    print("TIMEOUT: game did not answer in 180 s (is it still running?)"); sys.exit(1)
time.sleep(0.1)
sys.stdout.reconfigure(encoding="utf-8")
print(open(os.path.join(d, "state.txt"), encoding="utf-8").read())
