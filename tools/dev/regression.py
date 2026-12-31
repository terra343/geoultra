#!/usr/bin/env python3
"""regression.py - the VICE regression set, side by side, short output.

    tools/dev/regression.py [--jobs N] [SUITE ...]
    make regression [SUITES="..."] [JOBS=N]

A suite is a make target (CLAUDE.md, "Build and test"); its test programs
run as jobs of their own, N at a time (half the processors: with more, tests
that wait a fixed time for VICE become unreliable). First everything the
suites need is built, in this tree; then each job runs in

- a layer of its own over build/ (overlayfs in a mount namespace): it sees
  what was built and writes only to its layer, thrown away afterwards, so
  that no two jobs share a work file, a snapshot or a disk image, and a job
  may even build GeoUltra in another way (test-bypass);
- a network namespace of its own: VICE's monitor ports are its own too.

Printed per suite once its last job has ended: "ok" or "FAILED", the number
of passed and failed checks, its time (all jobs together), and its FAIL lines
(at most 10); a job that fails without a FAIL line shows its last lines. At
the end a total and what failed. Logs: build/regression/<suite>.log, a job's
output whole after a line "=== command"; the screens and other files of a
job that failed: build/regression/failed/. Exit code 1 when anything
failed. A check is a line starting "pass " or "FAIL", or ending "(pass)" or
"(FAIL)" (tests/bypass/hook.py). No sources may be changed meanwhile.
Linux with user namespaces. Own code.
"""
import argparse
import concurrent.futures
import glob
import json
import os
import re
import shlex
import shutil
import subprocess
import sys
import tempfile
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SUITES = ["conformance", "conformance81", "test-engine", "test-lang", "test-fonts", "test-native",
          "test-d71", "test-folders", "test-filedialog", "test-sysfont", "test-gush",
          "test-desktop", "test-print", "test-tobasic", "test-settings", "test-part81",
          "test-desktop81", "test-bypass", "test-keys", "test-c128", "test-desktop80"]
sys.path.insert(0, os.path.join(ROOT, "tools"))
import localcfg                                             # noqa: E402
if os.path.exists(os.path.join(localcfg.get("VICE_UCI_BIN", os.path.expanduser("~/.local/opt/vice-uci/bin")), "x128")):
    SUITES += ["test-uci", "test-inputdrv", "test-network"]      # (only where that VICE is installed)
LOGS = os.path.join(ROOT, "build", "regression")
TIMES = os.path.join(LOGS, "times.json")        # seconds per job, the last time: the longest start first
HARNESS = "tools/dev/harness/harness.py"
# The snapshots of GEOS 2.0 and GeoUltra at MainLoop, which many jobs start
# from: made (when out of date) by these, before the others.
SNAPSHOTS = {"conformance": HARNESS + " tests/conformance/gstring.py",
             "conformance81": HARNESS + " --set d81 tests/conformance81/alloc81.py"}
NEEDS = {"test-keys": "conformance"}            # (uses that suite's snapshot)
SHOW = 10
# $1 the job's folder: its layer over build/, then the command.
ISOLATE = ('ip link set lo up && mount -t overlay overlay -o userxattr,'
           'lowerdir="$PWD/build",upperdir="$1/up",workdir="$1/work" "$PWD/build" && shift && exec "$@"')


def make(*args, **more):
    return subprocess.run(["make", "--no-print-directory", *args], cwd=ROOT, text=True,
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT, **more)


def prerequisites(suites):
    text = open(os.path.join(ROOT, "Makefile")).read()
    out = ["all", "samples"]
    for suite in suites:
        for line in re.findall(r"^%s:(?!=)(.*)$" % re.escape(suite), text, re.M):
            out += [w for w in line.split() if w not in out and w not in suites]
    return out


def jobs_of(suite):
    """The suite's test programs; the whole suite as one job when its recipe
    does anything else."""
    # (-o: a rule that always runs, FORCE, would have everything built again)
    text = make("-n", "-o", "build/kernal/.bypass", "-o", "build/gen/years.inc", suite).stdout.replace("\\\n", " ")
    lines = [shlex.split(x) for x in text.splitlines() if x.strip()]
    lines = [["env"] + x if "=" in x[0] else x for x in lines]      # (NAME=value before the program)
    if not lines or not all(os.path.basename(next(w for w in x if "=" not in w and w != "env")).startswith("python")
                            for x in lines):
        return [["make", "--no-print-directory", suite]]
    out = []
    for words in lines:
        words = [f for w in words for f in (sorted(glob.glob(w, root_dir=ROOT)) if "*" in w else [w])]
        cases = [w for w in words if w.startswith("tests/conformance")]
        if len(cases) > 1:                      # the harness: a job per case file
            out += [[w for w in words if w not in cases] + [c] for c in cases]
        else:
            out.append(words)
    return out


def checks(lines):
    passed = sum(1 for x in lines if x.startswith("pass ") or x.endswith("(pass)"))
    return passed, [x for x in lines if x.startswith("FAIL") or x.endswith("(FAIL)")]


def run(command, work):
    folder = tempfile.mkdtemp(dir=work)
    for name in ("up", "work"):
        os.mkdir(os.path.join(folder, name))
    t0 = time.time()
    got = subprocess.run(["unshare", "-rnm", "sh", "-c", ISOLATE, "sh", folder] + command, cwd=ROOT,
                         stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    lines = got.stdout.decode(errors="replace").splitlines()
    passed, fails = checks(lines)
    ok = got.returncode == 0 and not fails
    if not ok:
        name = re.sub(r"[^\w.-]+", "-", " ".join(w for w in command[1:]))[-80:].strip("-")
        shutil.copytree(os.path.join(folder, "up"), os.path.join(LOGS, "failed", name), dirs_exist_ok=True,
                        ignore=lambda d, names: [n for n in names if not os.path.isdir(os.path.join(d, n))
                                                 and not n.endswith((".png", ".txt", ".log", ".ps", ".pdf"))])
    # (overlayfs leaves work/work without any rights)
    subprocess.run(["chmod", "-R", "u+rwX", folder], stderr=subprocess.DEVNULL)
    shutil.rmtree(folder, ignore_errors=True)
    return {"command": command, "ok": ok, "lines": lines, "passed": passed, "fails": fails,
            "seconds": time.time() - t0}


def report(suite, results):
    with open(os.path.join(LOGS, suite + ".log"), "w") as f:
        for r in results:
            f.write("=== %s\n%s\n" % (shlex.join(r["command"]), "\n".join(r["lines"])))
    fails = [x for r in results for x in r["fails"]]
    ok = all(r["ok"] for r in results)
    print("%-16s %-6s %4d passed %3d failed  %4.0fs" %
          (suite, "ok" if ok else "FAILED", sum(r["passed"] for r in results), len(fails),
           sum(r["seconds"] for r in results)), flush=True)
    for x in fails[:SHOW]:
        print("    " + x[:160])
    if len(fails) > SHOW:
        print("    ... %d more in build/regression/%s.log" % (len(fails) - SHOW, suite))
    for r in results:
        if not r["ok"]:
            print("    in: " + shlex.join(r["command"][1:]))
            for x in [] if r["fails"] else r["lines"][-5:]:
                print("    | " + x[:160])
    sys.stdout.flush()


def main():
    ap = argparse.ArgumentParser(usage="regression.py [--jobs N] [SUITE ...]")
    ap.add_argument("--jobs", type=int, default=max(1, (os.cpu_count() or 2) // 2))
    ap.add_argument("suites", nargs="*", default=SUITES)
    args = ap.parse_args()
    suites = args.suites or SUITES
    t0 = time.time()
    os.makedirs(LOGS, exist_ok=True)
    shutil.rmtree(os.path.join(LOGS, "failed"), ignore_errors=True)
    built = make(*prerequisites(suites))
    if built.returncode:
        print("the build failed:\n" + "\n".join(built.stdout.splitlines()[-8:]))
        sys.exit(1)
    for need in dict.fromkeys(NEEDS.get(s, s) for s in suites):
        if need in SNAPSHOTS:
            got = subprocess.run([sys.executable] + SNAPSHOTS[need].split(), cwd=ROOT, text=True,
                                 stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
            if got.returncode and "FAIL" not in got.stdout:
                print("no snapshot for %s:\n%s" % (need, got.stdout[-800:]))
                sys.exit(1)
    times = json.load(open(TIMES)) if os.path.exists(TIMES) else {}
    todo = [(s, i, c) for s in suites for i, c in enumerate(jobs_of(s))]
    order = sorted(todo, key=lambda j: -times.get(shlex.join(j[2]), 1e6))
    print("%d suites, %d test programs, %d at a time" % (len(suites), len(todo), args.jobs), flush=True)
    results = {s: {} for s in suites}
    size = {s: sum(1 for j in todo if j[0] == s) for s in suites}
    with tempfile.TemporaryDirectory(prefix="geoultra-reg-") as work, \
            concurrent.futures.ThreadPoolExecutor(args.jobs) as pool:
        futures = {pool.submit(run, c, work): (s, i) for s, i, c in order}
        for done in concurrent.futures.as_completed(futures):
            s, i = futures[done]
            r = results[s][i] = done.result()
            times[shlex.join(r["command"])] = round(r["seconds"], 1)
            if len(results[s]) == size[s]:
                report(s, [results[s][n] for n in sorted(results[s])])
    json.dump(times, open(TIMES, "w"), indent=1, sort_keys=True)
    everything = [r for s in suites for r in results[s].values()]
    bad = [s for s in suites if not all(r["ok"] for r in results[s].values())]
    print("total: %d of %d suites ok, %d checks passed, %d failed, %.0f min (logs: build/regression/)" %
          (len(suites) - len(bad), len(suites), sum(r["passed"] for r in everything),
           sum(len(r["fails"]) for r in everything), (time.time() - t0) / 60))
    slow = sorted(everything, key=lambda r: -r["seconds"])[:3]
    print("longest: " + ", ".join("%s %.0fs" % (" ".join(r["command"][1:]), r["seconds"]) for r in slow))
    if bad:
        print("failed: " + " ".join(bad))
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
