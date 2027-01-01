"""Validate the example contract and optionally test a trusted local CLI."""
import argparse
import json
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RULES = "examples/boot.json"
KINDS = ["brownout", "panic", "task_watchdog", "interrupt_watchdog", "heap_corruption"]


def require(condition, detail):
    if not condition:
        raise ValueError(detail)


def read_json(path):
    return json.loads((ROOT / path).read_text(encoding="utf-8"))


def canonical(value):
    return json.dumps(value, sort_keys=True, allow_nan=False)


def check_case(case, rules):
    """Check annotations against the fixtures. This is not a device parser."""
    name = case["name"]
    require(re.fullmatch(r"[a-z][a-z0-9-]*", name), "Bad fixture name")
    require(case["input"] == f"examples/{name}.txt", name)
    data = (ROOT / case["input"]).read_text(encoding="utf-8")
    lines = data.splitlines()
    require(lines and data.endswith("\n") and "\x00" not in data, name)
    report = case["analyze"]
    require(set(report) == {"schema", "boot_lines", "restarts", "events"}, name)
    require(report["schema"] == 1, name)
    boots = report["boot_lines"]
    require(boots == [i for i, line in enumerate(lines, 1) if line.startswith("rst:0x")], name)
    require(report["restarts"] == (len(boots) - 1 if boots else None), name)
    last = 0
    for event in report["events"]:
        require(set(event) == {"line", "kind", "session"}, name)
        n = event["line"]
        require(last < n <= len(lines) and n not in boots, name)
        require(event["session"] == sum(b <= n for b in boots), name)
        require(event["kind"] in KINDS, name)
        last = n
    failures = []
    if not boots:
        failures.append("no_boot")
    elif len(boots) - 1 > rules["max_restarts"]:
        failures.append("restart_limit")
    if any(e["kind"] in rules["forbid"] for e in report["events"]):
        failures.append("forbidden_event")
    for start, end in zip(boots, boots[1:] + [len(lines) + 1]):
        stream = iter(lines[start:end - 1])
        if not all(m in stream for m in rules["required_in_order"]):
            failures.append("missing_sequence")
            break
    require(canonical(case["test"]) == canonical(dict(report, violations=failures)), name)
    require(case["exit"] == int(bool(failures)), name)


def exercise(binary, case, mode):
    cmd = [binary, mode, case["input"], "--format", "json"]
    if mode == "test":
        cmd += ["--rules", RULES]
    proc = subprocess.run(cmd, cwd=ROOT, capture_output=True, timeout=10, check=False)
    label = case["name"] + " / " + mode
    require(proc.returncode == (0 if mode == "analyze" else case["exit"]), label + " exit")
    require(not proc.stderr, label + " unexpected stderr")
    require(canonical(json.loads(proc.stdout.decode("utf-8"))) == canonical(case[mode]),
            label + " JSON differs from tests/cases.json")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bin", type=Path, help="Trusted locally built executable")
    arg = parser.parse_args()
    cases = read_json("tests/cases.json")
    rules = read_json(RULES)
    require(rules == dict(version=1, required_in_order=["sensor ready", "app ready"],
                          forbid=KINDS, max_restarts=0), "Example policy drift")
    require(len({c["name"] for c in cases}) == len(cases) > 0, "Duplicate or missing cases")
    require({p.stem for p in (ROOT / "examples").glob("*.txt")} ==
            {c["name"] for c in cases}, "Fixture list drift")
    for case in cases:
        check_case(case, rules)
    require({e["kind"] for c in cases for e in c["analyze"]["events"]} == set(KINDS),
            "Missing event coverage")
    print(f"Validated {len(cases)} annotated fixtures and expected policy results.")
    if arg.bin:
        binary = arg.bin.resolve(strict=True)
        for case in cases:
            for mode in ("analyze", "test"):
                exercise(binary, case, mode)
        print(f"Passed {len(cases) * 2} CLI calls.")
    else:
        print("Fixture checks only. No CLI was executed.")


if __name__ == "__main__":
    main()
