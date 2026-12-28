#!/usr/bin/env python3
"""Local process tests with synthetic data and one read-only Git commit lookup."""
import argparse
import json
from pathlib import Path
import sqlite3
import statistics
import subprocess
import sys
import tempfile
import time

parser = argparse.ArgumentParser()
parser.add_argument('binary', type=Path)
parser.add_argument('--scratch', type=Path, required=True)
options = parser.parse_args()
exe = options.binary.resolve()
work = Path(tempfile.mkdtemp(prefix='check-', dir=options.scratch.resolve()))
home = work / 'owner'
base = [str(exe), '--home', str(home)]
sha = json.loads(subprocess.check_output([exe, 'git-head']))['commit']
checks = []


def call(*args, fail=False):
    p = subprocess.run(base + list(args), cwd=work, capture_output=True, text=True)
    assert (p.returncode != 0) == fail, (args[0], p.returncode, p.stderr)
    if not fail:
        return json.loads(p.stdout)


def dump(name, data):
    (work / name).write_text(json.dumps(data))


def ok(label):
    checks.append(label)


assert call('preflight')['allowed']
for key in ['a', 'b']:
    call('plan', f'plan-{key}', key, '1.0', sha, 'synthetic-private', 'Check position')
assert not call('plan', 'plan-b', 'b', '1.0', sha, 'synthetic-private', 'Check position')['recorded']
call('plan', 'plan-b', 'b', '1.0', sha, 'changed', 'changed', fail=True)
ok('idempotent append and collision refusal')
# Two distinct client processes. An admitted client deliberately exits without releasing.
jobs = [subprocess.Popen(base + ['claim', k, k, 'xcode', k, '2'], cwd=work,
                         stdout=subprocess.PIPE, stderr=subprocess.PIPE) for k in ['a', 'b']]
results = [j.communicate() for j in jobs]
assert sorted(j.returncode for j in jobs) == [0, 1] and any(b'Ocupado' in err for _,err in results)
winner = call('status')['active'][0]['token']
ok('exclusive lease across two processes')
proof = {'revision': {'stream':'a', 'version':'1.0', 'sha':sha}, 'target':'fixture', 'result':'passed',
         'passed':2, 'failed':0, 'skipped':0, 'started':1000, 'ended':1001}
for invalid in [dict(proof,passed=0),dict(proof,failed=1),dict(proof,revision=dict(proof['revision'],sha='f'*40))]:
    dump('bad.json',invalid)
    call('proof','bad','bad.json',fail=True)
ok('zero count, false success and stale revision blocked')
dump('receipt.json',proof)
call('proof','receipt','receipt.json')
summary = dict(result='Failed',passedTests=1,failedTests=1,skippedTests=0,totalTestCount=2,startTime=1002,finishTime=1003)
dump('summary.json',summary)
call('summary','summary','b','1.0',sha,'fixture','summary.json')
assert call('status')['work'][1]['result'] == 'failed'
ok('summary adapter preserved failure')
key = call('status')['work'][0]['key']
scope = ['a','mockUpload',key['artifact'],str(key['sequence'])]
call('grant','g',*scope,'60')
call('revoke','rev','g')
call('consume','use','g',*scope,fail=True)
call('grant','g2',*scope,'60')
call('consume','used','g2',*scope)
call('consume','replay','g2',*scope,fail=True)
ok('revocation and replay blocked, local simulation only')
# Interrupt a genuine SQLite write transaction, with no COMMIT.
before = call('audit')['revision']
crash = subprocess.run([sys.executable,'-c',"""
import os,sqlite3,sys
db=sqlite3.connect(sys.argv[1])
db.execute("BEGIN IMMEDIATE")
db.execute("INSERT INTO events(k,payload,digest) VALUES('unfinished',zeroblob(100000),zeroblob(1))")
os._exit(77)
""",str(home/'board.sqlite')])
assert crash.returncode == 77 and call('audit')['revision']==before and before > 8
ok('uncommitted writer terminated, checkpoint and full replay agree')
while call('status')['active']:
    time.sleep(0.1)
call('claim','after','a','xcode','recovered','60')
call('release','stale','xcode',winner,fail=True)
ok('lease reclaimed after expiry and stale release denied')
call('packet','packet.json')
p = json.loads((work/'packet.json').read_text())
reply = dict(schema=1,workspace=p['workspace'],items=[dict(id='00000000-0000-4000-8000-000000000007',
             key=key,action='review',note='private-marker',created=int(time.time()))])
dump('reply.json',reply)
assert call('receive','reply.json')['accepted']==1 and call('receive','reply.json')['accepted']==0
call('packet','ack.json')
assert reply['items'][0]['id'] in json.loads((work/'ack.json').read_text())['acknowledged']
ok('private packet, reply deduplication and acknowledgement')
assert all(isinstance(v,int) for v in call('report').values()) and 'private' not in json.dumps(call('report'))
ok('public report has counts only')
# Fixed task: recover two revisions, the xcode holder and first verdict.
# Count shell invocations and wall time. The baseline only reads prepared files.
brief = call('status')
items = [item['revision']['sha'] for item in brief['work']] + [brief['active'][0]['holder'],brief['work'][0]['result']]
for index,item in enumerate(items):
    (work/f'field{index}').write_text(item)
manual, tool = [], []
for i in range(11):
    for kind in (['cli','files'] if i%2 else ['files','cli']):
        start = time.perf_counter_ns()
        if kind == 'files':
            values = [subprocess.check_output(['/bin/cat',f'field{index}'],cwd=work,text=True) for index in range(4)]
        else:
            now = call('status')
            values = [v['revision']['sha'] for v in now['work']] + [now['active'][0]['holder'],now['work'][0]['result']]
        elapsed = (time.perf_counter_ns() - start)/1e6
        assert values == items
        (manual if kind == 'files' else tool).append(round(elapsed,3))
call('release','done','xcode','after')
ok('same four values recovered')
print(json.dumps(dict(commit=sha,checks=checks,events=call('audit')['revision'],runs=len(tool),
      preparedFiles=dict(commands=4,medianMs=statistics.median(manual),ms=manual),
      cli=dict(commands=1,medianMs=statistics.median(tool),ms=tool)),indent=2))
