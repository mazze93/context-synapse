#!/usr/bin/env python3
"""Run one contextsynapse CLI case and emit its result as one JSON value.

reprocheck compares programs that print a single JSON value on stdout. The CLI
prints text, so this wrapper captures (exit code, stdout, stderr) per case.

    run_cli.py run <baseline|candidate> <case>
    run_cli.py limits

The binary comes from the environment, never from a committed path:
    CS_BASELINE_BIN   build of the reference revision (e.g. main)
    CS_CANDIDATE_BIN  build under test

Safety. On macOS, FileManager.homeDirectoryForCurrentUser follows
CFFIXED_USER_HOME (not $HOME). Existing CLI tests already rely on that; this
harness does the same and points CFFIXED_USER_HOME (plus HOME) at a throwaway
directory so a candidate that initialises SynapseCore cannot touch the real
Application Support tree or study ledger. CONTEXT_SYNAPSE_HOME is set for
instrument scripts that honour it; the Swift binary does not read it.

Defense in depth: every case is still --session-diff, which exits before
SynapseCore initialises. CASES below is asserted to stay that way; do not add
stateful verbs (--record, --export-events, …) without keeping the
CFFIXED_USER_HOME sandbox. Fixtures are synthetic.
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

# Guard: only --session-diff may run here; stateful verbs need the sandbox below
# and still deserve an explicit review before being added.
for _name, _args in CASES.items():
    assert _args and _args[0] == "--session-diff", f"{_name}: stateful verbs are not allowed"

LIMITS = """\
Blind to: any CLI verb other than --session-diff; behavior that needs live
state (ledger, config, regions); the SwiftUI app; network clients (AIClient);
timing or concurrency behavior. Compares stdout/exit code/stderr text only, so
a change that preserves those but alters side effects is invisible here.
State is sandboxed via CFFIXED_USER_HOME (and HOME) to a throwaway directory —
the same redirect existing CLI tests use — so SynapseCore cannot reach the
real Application Support tree. Instrument scripts that honour
CONTEXT_SYNAPSE_HOME are pointed at the same scratch. Cases remain
--session-diff-only as defense in depth. Fixtures are synthetic. A passing
run means 'identical on these 4 cases'."""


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
        # CFFIXED_USER_HOME is what FileManager.homeDirectoryForCurrentUser
        # honours on macOS (HOME alone is not enough). Match UserIdentifierCLITests.
        env = {
            "PATH": "/usr/bin:/bin",
            "HOME": scratch,
            "CFFIXED_USER_HOME": scratch,
            "CONTEXT_SYNAPSE_HOME": os.path.join(scratch, "Library", "Application Support", "ContextSynapse"),
        }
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
