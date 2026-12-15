#!/usr/bin/env python3
"""Run one contextsynapse CLI case and emit its result as one JSON value.

reprocheck compares programs that print a single JSON value on stdout. The CLI
prints text, so this wrapper captures (exit code, stdout, stderr) per case.

    run_cli.py run <baseline|candidate> <case>
    run_cli.py limits

The binary comes from the environment, never from a committed path:
    CS_BASELINE_BIN   build of the reference revision (e.g. main)
    CS_CANDIDATE_BIN  build under test

Safety: the CLI runs with HOME and CONTEXT_SYNAPSE_HOME pointed at a throwaway
directory, so a regression that writes state can never touch the real
~/Library/Application Support/ContextSynapse (study ledger included). Fixtures
are synthetic; nothing here reads real run logs.
"""
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
FX = HERE / "fixtures"

# case -> CLI args (after the binary). Every case is a pure function of its
# fixture files: --session-diff exits before SynapseCore state is initialised.
CASES = {
    "diff-normal": ["--session-diff", str(FX / "before-snapshot.json"), str(FX / "after-snapshot.json")],
    "diff-missing-snapshot": ["--session-diff", str(FX / "no-snapshot.json"), str(FX / "after-snapshot.json")],
    "diff-nonfinite": ["--session-diff", str(FX / "nonfinite.json"), str(FX / "after-snapshot.json")],
    "diff-bad-usage": ["--session-diff", str(FX / "before-snapshot.json")],
}

LIMITS = """\
Blind to: any CLI verb other than --session-diff; behavior that needs live
state (ledger, config, regions); the SwiftUI app; network clients (AIClient);
timing or concurrency behavior. Compares stdout/exit code/stderr text only, so
a change that preserves those but alters side effects is invisible here.
Fixtures are synthetic. A passing run means 'identical on these 4 cases'."""


def run(label: str, case: str) -> int:
    env_key = {"baseline": "CS_BASELINE_BIN", "candidate": "CS_CANDIDATE_BIN"}.get(label)
    if env_key is None or case not in CASES:
        print(f"usage: run <baseline|candidate> <{'|'.join(CASES)}>", file=sys.stderr)
        return 2
    binary = os.environ.get(env_key, "")
    if not binary or not os.access(binary, os.X_OK):
        print(f"{env_key} must name an executable build", file=sys.stderr)
        return 2
    with tempfile.TemporaryDirectory() as scratch:
        env = {"PATH": "/usr/bin:/bin", "HOME": scratch, "CONTEXT_SYNAPSE_HOME": scratch}
        proc = subprocess.run([binary, *CASES[case]], env=env, cwd=scratch,
                              capture_output=True, text=True, timeout=60)
    out = {"case": case, "exit_code": proc.returncode, "stdout": proc.stdout, "stderr": proc.stderr}
    sys.stdout.write(json.dumps(out, sort_keys=True, indent=2, ensure_ascii=False) + "\n")
    return 0  # the CLI's own exit code is data, not this wrapper's status


def main(argv: list) -> int:
    if len(argv) == 2 and argv[1] == "limits":
        print(LIMITS)
        return 0
    if len(argv) == 4 and argv[1] == "run":
        return run(argv[2], argv[3])
    print(__doc__, file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
