"""Four real copies of the game over a poor connection, then compares what each one saw."""

import json
import math
import os
import subprocess
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
GODOT = os.environ.get("GODOT", os.path.join(ROOT, ".tools/Godot.app/Contents/MacOS/Godot"))
PORT = int(os.environ.get("TEST_PORT", 24691))
PROXY = PORT + 1
RUN_SPEED = 5.2


def peer(role, port):
    command = [GODOT, "--headless", "--path", ROOT, "res://tests/network/peer.tscn", "--", role, str(port)]
    return subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)


# 60 ms there and back, +-10 ms each way, 2% lost.
proxy = subprocess.Popen([sys.executable, os.path.join(ROOT, "tests/network/bad_network.py"), str(PROXY), str(PORT), "30", "10", "0.02"])
peers = {role: peer(role, PORT if role == "host" else PROXY) for role in ("host", "runner", "cheater", "watcher")}
results, problems, stuck = {}, [], []
try:
    for role, process in peers.items():
        output, _ = process.communicate(timeout=60)
        if "ERROR" in output:
            problems.append(f"{role} logged errors:\n{output}")
        line = next((x for x in output.splitlines() if x.startswith("RESULT ")), None)
        stuck += [f"{role}: {x}" for x in output.splitlines() if x.startswith("STUCK")]
        results[role] = json.loads(line[7:]) if line else {"timeout": True}
finally:
    for process in [*peers.values(), proxy]:
        process.kill()


def check(name, passed, detail):
    print(f"{'PASS' if passed else 'FAIL'}  {name}: {detail}")
    if not passed:
        problems.append(name)


for role, result in results.items():
    if result.get("timeout"):
        problems.append(f"{role} never finished: {result}")
if not problems:
    host, runner, cheater, watcher = (results[r] for r in ("host", "runner", "cheater", "watcher"))
    mine, bad = runner["id"], cheater["id"]
    gap = math.dist(runner["position"], host["end"][mine])
    check("runner and host agree", gap < 0.05, f"{gap:.3f} m apart")
    moved = math.dist(host["start"][mine], host["end"][mine])
    check("runner moved", moved > 4, f"{moved:.1f} m")
    check("no visible snap", runner["biggest_step"] < 0.25, f"largest step {runner['biggest_step']:.3f} m (normal 0.087)")
    seen = math.dist(watcher["sees"][mine], host["end"][mine])
    check("others see the runner there", seen < 0.1, f"{seen:.3f} m apart")
    allowed = RUN_SPEED * 68 / 60 * 1.02  # one second plus the 8-tick catch-up allowance
    speed = host["fastest"][bad]
    check("cheater gains no speed", 1 < speed <= allowed, f"{speed:.2f} m in its best second, limit {allowed:.2f}")
    pushed = math.dist(host["start"]["1"], host["end"]["1"])
    check("cheater cannot move others", pushed < 0.001, f"host character moved {pushed:.3f} m")
    check("the fight was the runner's", host["fighter"] == mine, host["fighter"])
    check("every blow is one the data allows", set(runner["blows"]) <= {14, 18} and sum(runner["blows"]) >= 110, runner["blows"])
    check("monster dies for everybody", runner["monster_health"] == 0 and watcher["saw_monster_die"], runner["monster_health"])
    check("health agrees after the fight", runner["health"] == host["fighter_health"], f"{runner['health']} and {host['fighter_health']}")
    back = math.dist(runner["returned_at"], host["returned_at"])
    check("dies and comes back healthy", runner["health_after_return"] == 100 and back < 0.05, f"{runner['health_after_return']} health, {back:.3f} m apart")
    check("leaving removes the character", host["players_after_two_left"] == 2, host["players_after_two_left"])
    check("Esc asks before leaving", host["asked_before_leaving"], host["asked_before_leaving"])
    check("Esc returns the host to the menu", host["back_in_menu"], host["back_in_menu"])
    check("host leaving is explained", "anfitrião" in watcher.get("ended", ""), watcher.get("ended"))
for line in stuck:
    print(line)
for problem in problems:
    print("PROBLEM", problem)
sys.exit(1 if problems else 0)
