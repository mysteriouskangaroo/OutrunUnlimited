"""Local timing regressions on the two verified source-built OutRun packages."""
from concurrent.futures import ThreadPoolExecutor
import subprocess
import tempfile
from project import Path, cfg, digest, json, require

PROBE = Path("tests/performance.lua").resolve()
OUT = Path("src/outrun-unlimited/build/performance.json")
MODES = ("original", "classic", "unlimited")
EDGES = {30:"gas", 82:"right", 111:"left", 152:"brake", 181:"gas",
         203:"right", 232:"left", 263:"brake", 276:"shift", 331:"shift"}
# Reviewed ceilings for the fixed stimuli. A skipped service opportunity
# stretches the stream. Losing even one byte actually written is a failure.
SLOTS = {"original": (0, 9), "classic": (0, 9), "unlimited": (1, 28)}


def package(tree):
    src = Path("src", tree, "asm")
    out = src.parent / "build"
    info = json.loads((out / "verification.json").read_text())
    require(info["tree"] == tree and info["status"] == "passed" and
            info["mame"] == "smoke passed", tree + " must pass the local build")
    archive = out / "outrun.7z"
    require(digest(archive.read_bytes()) == info["archive"], f"stale {archive}")
    require(info["source"] == digest(b"".join(p.name.encode()+p.read_bytes()
                                             for p in sorted(src.iterdir()))), f"stale {src}")
    return {"source":info["source"], "archive":info["archive"]}


def parse(log, mode, case):
    result = dict(mode=mode, scenario=case, times_us={}, events={}, stages=[],
                  inputs=[], service_gaps=[])
    complete = []
    for line in log.splitlines():
        tag, *v = line.split("\t")
        if tag == "period":
            result["period_us"] = float(v[0])
        elif tag == "time":
            result["times_us"][v[0]] = dict(samples=int(v[1]), mean=float(v[2]),
                                             max=float(v[3]), worst_frame=int(v[4]))
        elif tag == "event":
            result["events"][v[0]] = int(v[1])
        elif tag == "stage":
            result["stages"].append(list(map(int, v)))
        elif tag == "input":
            result["inputs"].append([v[0], *map(int, v[1:])])
        elif tag == "gap":
            result["service_gaps"].append([int(v[0]), int(v[1]), v[2], int(v[3])])
        elif tag == "complete":
            complete.append(v)
    taps = "11" if case == "drive" else "12"
    require(complete == [[mode, case, taps]] and "LUA ERROR" not in log and
            "unexpected\t" not in log, f"{mode} {case} incomplete\n{log[-700:]}")
    return result


def run(pair, builds):
    mode, case = pair
    tree = "originals" if mode == "original" else "outrun-unlimited"
    out = Path("src", tree, "build").resolve()
    work = out / f"perf-{mode}-{case}"
    work.mkdir(exist_ok=True)
    archive = out / "outrun.7z"
    tune = json.loads((OUT.parent/"verification.json").read_text())["speed"]
    exe = Path(cfg["mame"])
    log = work / "log.txt"
    print(f"Starting {mode} {case}", flush=True)
    with tempfile.TemporaryDirectory(dir=work) as tmp, log.open("w") as stream:
        # No cfg, NVRAM, alternate zip or loose chips from an installed game.
        scratch = Path(tmp)
        (scratch / "roms").mkdir()
        data = archive.read_bytes()
        require(digest(data) == builds[tree]["archive"], f"archive changed: {archive}")
        (scratch / "roms/outrun.7z").write_bytes(data)
        script = scratch / "start.lua"
        script.write_text(f'assert(loadfile("{PROBE.as_posix()}"))("{mode}","{case}",'
                          f'{tune["top_kmh"]},{tune["final_drive"]})')
        seconds = 50 if case == "drive" else 310
        proc = subprocess.run([exe, "outrun", "-noreadconfig", "-rompath", scratch/"roms",
            "-window", "-video", "none", "-sound", "none", "-nothrottle", "-skip_gameinfo",
            "-seconds_to_run", str(seconds), "-autoboot_delay", "0", "-autoboot_script",
            script, "-pluginspath", exe.parent/"plugins"], cwd=scratch, stdout=stream,
            stderr=subprocess.STDOUT, timeout=seconds*6)
    require(proc.returncode == 0, str(log))
    result = parse(log.read_text(errors="replace"), mode, case)
    t, e = result["times_us"], result["events"]
    print(f"{mode} {case} peaks in us: main {t['main']['max']}, sub {t['sub']['max']}, "
          f"skipped sound slots {e.get('missed_slots',0)}, bytes {e['received']}/{e['sent']}", flush=True)
    return result


def check(row, original, top_kmh=333):
    mode, case = row["mode"], row["scenario"]
    events, times = row["events"], row["times_us"]
    frames, period = events["frames"], row["period_us"]
    def expect(ok, msg):
        require(ok, f"{mode} {case} {msg}")
    expect(abs(period - 1048000000/62937) < 0.01, "video period")
    for key in ("main_late sub_late phase_error unfinished overwrite orphan fifo_overwrite "
                "fifo_mismatch lost wrong_byte undelivered outstanding_byte dropped timeout "
                "extra_slots main_over_budget sub_over_budget").split():
        expect(events.get(key, 0) == 0, key)
    expect(events["main_late"] == events["sub_late"] == 0, "missing late counters")
    expect(events["vblank"] == events["sub_irq"] == frames, "vblank")
    for key in ("main", "sub", "publish", "swap", "road"):
        expect(abs(2*events[key]-frames) <= 1 and events[key+"_gap"] == 2 and
               not events.get(key+"_irregular"), key+" cadence")
    for cpu in ("main", "sub"):
        stat = times[cpu]
        expect(events[cpu]-1 <= stat["samples"] <= events[cpu] and
               0 < stat["mean"] <= stat["max"] < 2*period, cpu+" deadline")
        ref = original["times_us"][cpu]
        expect(stat["max"] <= ref["max"]+1000 and stat["mean"] <= ref["mean"]*1.05,
               cpu+" workload grew")
    expect(times["irq4_window"]["samples"] >= frames-1 and
           times["irq4_window"]["max"] <= original["times_us"]["irq4_window"]["max"] + 1000 and
           times["irq4_window"]["max"] < period, "main interrupt window")
    expect(times["publish_to_swap"]["samples"] >= events["swap"]-1 and
           times["publish_to_swap"]["max"] < period, "sprite handoff")
    gaps = row["service_gaps"]
    missed = events.get("missed_slots", 0)
    expect(all(1 <= g[3] <= 2 for g in gaps) and
           missed == sum(3-g[3] for g in gaps) <= SLOTS[mode][case=="tour"], "sound slots")
    expect(events["sent"] == events["received"] == times["delivery"]["samples"] ==
           3*frames-missed and times["audio_gap"]["samples"] == events["sent"]-1,
           "sound byte counts")
    expect(times["delivery"]["max"] < 50 and times["audio_gap"]["max"] <= period+50,
           "sound link timing")
    expect(events["queued"] == times["command_wait"]["samples"] > 0 and
           events["queue"] < 32 and times["command_wait"]["max"] < (5 if case == "drive" else 18)*period, "sound FIFO")
    if case == "drive":
        expect(events["cars"] >= 5 and events["busy"] >= 250 and events["sprites"] >= 100
               and events["crashes"] == events["recovered"] == 1, "traffic or crash coverage")
        expect([(v[1], v[0]) for v in row["inputs"]] == list(EDGES.items()), "missing input")
        for sample, base in zip(row["inputs"], original["inputs"], strict=True):
            key, frame, read, effect, swap = sample
            expect(0 < read <= effect < swap <= 11 and
                   all(a <= b for a,b in zip(sample[2:],base[2:])), f"{key} frame {frame}")
    else:
        unlimited = mode == "unlimited"
        slots = ([8*i+j for i in range(5) for j in range(i,-1,-1)] if unlimited
                 else [0,9,17,26,34])
        expect([(n,s) for n,s,_ in row["stages"]] == list(enumerate(slots,1))
               and events["finish"] == 1, "route or finish")
        for n in range(1,len(slots)+1):
            expect(events[f"cap_{n}"] >= 10 and events[f"speed_{n}"] == (top_kmh if unlimited else 293),
                   f"stage {n} speed")
            for cpu in ("main","sub"):
                expect(times[f"{cpu}_stage{n}"]["samples"] > 0 and
                       times[cpu+"_fork"]["samples"] > 0, f"stage {n} coverage")


def main():
    report = {"status":"incomplete", "cases":[]}
    OUT.parent.mkdir(exist_ok=True)
    def save():
        OUT.write_text(json.dumps(report, indent=2, sort_keys=True)+"\n")
    save()
    try:
        report["mame"] = subprocess.check_output([cfg["mame"], "-version"], text=True).strip()
        report["probe"] = digest(PROBE.read_bytes())
        report["runner"] = digest(Path(__file__).read_bytes())
        builds = report["builds"] = {tree:package(tree) for tree in ("originals","outrun-unlimited")}
        report["speed"] = json.loads((OUT.parent/"verification.json").read_text())["speed"]
        pairs = [(mode,case) for case in ("drive","tour") for mode in MODES]
        with ThreadPoolExecutor(max_workers=2) as pool:
            for result in pool.map(lambda pair: run(pair, builds), pairs):
                report["cases"].append(result)
                save()
        for tree, info in builds.items():
            require(info == package(tree), tree+" changed during test")
        require(report["probe"] == digest(PROBE.read_bytes()) and
                report["runner"] == digest(Path(__file__).read_bytes()), "test scripts changed")
        for row in report["cases"]:
            check(row, next(r for r in report["cases"] if r["mode"]=="original"
                            and r["scenario"]==row["scenario"]), report["speed"]["top_kmh"])
        report["status"] = "passed"
    except Exception as exc:
        report.update(status="failed", error=str(exc))
        raise
    finally:
        save()
    print("Passed six timing scenarios.", OUT)


if __name__ == "__main__":
    main()
