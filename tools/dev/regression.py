#!/usr/bin/env python3
"""regression.py - the VICE regression set with short output.

    tools/dev/regression.py [SUITE ...]      (make regression [SUITES="..."])

Runs each suite (a make target) one after the other; its whole output goes
to build/regression/<suite>.log. Printed per suite: "ok" or "FAILED", the
number of passed and failed checks, its time, and its FAIL lines (at most
10, the rest is in the log); at the end a total and the suites that failed.
A suite whose make fails without a FAIL line (a build error, a crash)
shows its last log lines. Exit code 1 when any suite failed. Without
arguments: the full set below (every VICE suite; CLAUDE.md, "Build and
test"). A check is a line starting "pass " or "FAIL", or ending "(pass)"
or "(FAIL)" (tests/bypass/hook.py). Own code.
"""
import os
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SUITES = ["conformance", "conformance81", "test-engine", "test-lang", "test-fonts", "test-native",
          "test-d71", "test-folders", "test-filedialog", "test-sysfont", "test-gush",
          "test-desktop", "test-print", "test-tobasic", "test-settings", "test-part81",
          "test-desktop81", "test-bypass", "test-keys", "test-c128"]
SHOW = 10


def run(suite, logdir):
    log = os.path.join(logdir, suite + ".log")
    t0 = time.time()
    with open(log, "w") as f:
        code = subprocess.call(["make", suite], cwd=ROOT, stdout=f, stderr=subprocess.STDOUT)
    secs = time.time() - t0
    lines = open(log, errors="replace").read().splitlines()
    passed = sum(1 for x in lines if x.startswith("pass ") or x.endswith("(pass)"))
    fails = [x for x in lines if x.startswith("FAIL") or x.endswith("(FAIL)")]
    ok = code == 0 and not fails
    print("%-16s %-6s %4d passed %3d failed  %4.0fs" %
          (suite, "ok" if ok else "FAILED", passed, len(fails), secs), flush=True)
    for x in fails[:SHOW]:
        print("    " + x[:160])
    if len(fails) > SHOW:
        print("    ... %d more in %s" % (len(fails) - SHOW, log))
    if not ok and not fails:
        for x in lines[-5:]:
            print("    | " + x[:160])
    return ok, passed, len(fails)


def main():
    suites = sys.argv[1:] or SUITES
    logdir = os.path.join(ROOT, "build", "regression")
    os.makedirs(logdir, exist_ok=True)
    t0 = time.time()
    bad, total_p, total_f = [], 0, 0
    for s in suites:
        ok, p, f = run(s, logdir)
        total_p += p
        total_f += f
        if not ok:
            bad.append(s)
    print("total: %d of %d suites ok, %d checks passed, %d failed, %.0f min (logs: build/regression/)" %
          (len(suites) - len(bad), len(suites), total_p, total_f, (time.time() - t0) / 60))
    if bad:
        print("failed: " + " ".join(bad))
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
