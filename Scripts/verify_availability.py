#!/usr/bin/env python3
"""Exercise only the public CLI with an isolated Atlas fixture. No external services."""
import argparse
import json
from pathlib import Path
from statistics import median
from subprocess import run
from tempfile import mkdtemp
from time import perf_counter

parser = argparse.ArgumentParser()
parser.add_argument("binary", type=Path)
parser.add_argument("--scratch", required=True, type=Path)
parser.add_argument("--site-data", type=Path, help="write a public, time-normalized fixture")
args = parser.parse_args()
if not __debug__:
    raise SystemExit("Run without -O to keep assertions enabled")
work = Path(mkdtemp(prefix="atlas-", dir=args.scratch.resolve()))
cli = [str(args.binary.resolve()), "--home", str(work / "owner")]


def call(*params, reject=False):
    process = run([*cli, *params], cwd=work, text=True, capture_output=True)
    assert process.returncode == (1 if reject else 0), (params[0], process.stderr)
    if not reject:
        return json.loads(process.stdout)


stages = ["pending", "signed", "sent", "processing", "available"]
summary = []
for i, stage in enumerate(stages):
    state = call("demo-ab", stage)
    assert state == call("availability") == call("demo-ab", stage)
    assert state["simulation"] and state["grants"] == 0
    assert state["currentRevision"] == ("A" if i == 0 else "B")
    assert state["stage"] == stage and state["availableForInternalTesting"] == (i == 4)
    builds = state["delivery"]["builds"]
    receipts = builds[-1]["receipts"]
    assert [r["stage"] for r in receipts] == stages[1:i+1]
    assert len(builds) == (1 if i == 0 else 2)
    assert not builds[-1]["feedback"]
    if i:
        assert builds[0]["replaced"] == builds[1]["created"]
        assert len(builds[0]["feedback"]) == 1
        assert builds[0]["feedback"][0]["key"] == builds[0]["key"]
        assert receipts[-1]["key"] == builds[1]["key"]
        assert receipts[-1] == call("receipt", receipts[-1]["reference"])
    step = {"stage": stage, "answer": state["answer"], "revision": state["currentRevision"],
            "available": state["availableForInternalTesting"], "count": i}
    if i:
        receipt = receipts[-1]
        step.update({key: receipt[key] for key in ("source", "signal", "reference")})
        step["elapsed"] = receipt["observed"] - builds[0]["created"]
    summary.append(step)

board = call("audit")
assert board == call("status") and board["delivery"] == state["delivery"]
assert call("packet", "atlas.json")["written"]
packet = json.loads((work / "atlas.json").read_text())
assert packet["delivery"] == board["delivery"]
assert board["requests"] == builds[0]["feedback"] and not board["grants"]
reply = {"workspace": packet["workspace"], "schema": 1, "items": board["requests"]}
(work / "reply.json").write_text(json.dumps(reply))
assert call("receive", "reply.json")["accepted"] == 0
assert call("receive", "reply.json")["accepted"] == 0
a = builds[0]["key"]
call("grant", "old", "atlas", "review", a["artifact"], str(a["sequence"]), "60", reject=True)
call("demo-ab", "processing", reject=True)
call("receipt", "bench://receipt/missing", reject=True)
assert call("audit") == board

# Compare equivalent receipt retrieval, alternating order to reduce warm-up bias.
def separate():
    return [call("receipt", r["reference"]) for r in receipts]


def together():
    return call("availability")["delivery"]["builds"][-1]["receipts"]


timings = {f.__name__: [] for f in (separate, together)}
for index in range(11):
    for read in ((separate, together) if index % 2 else (together, separate)):
        begin = perf_counter()
        assert read() == receipts
        timings[read.__name__].append((perf_counter() - begin) * 1000)

example = {"steps": summary, "note": builds[0]["feedback"][0]["note"], "grants": state["grants"]}
if args.site_data:
    # Only synthetic labels, relative times and local references. No paths, IDs or screenshots.
    args.site_data.write_text("window.atlas = " + json.dumps(example, ensure_ascii=False, indent=2) + ";\n")
print(json.dumps(dict(example, events=board["revision"], duplicateInserts=0, historicalNotes=1,
                      medianWallMs={k: round(median(v), 2) for k, v in timings.items()},
                      samplesPerMethod=11, cliCalls={"separate": 4, "together": 1}), ensure_ascii=False, indent=2))
