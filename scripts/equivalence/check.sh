#!/usr/bin/env bash
# check.sh — prove a contextsynapse build behaves identically to a baseline.
#
#   CS_BASELINE_BIN=/path/to/main/contextsynapse \
#     scripts/equivalence/check.sh <candidate-binary>
#   scripts/equivalence/check.sh limits
#
# Stages (each prints one `STAGE <name>: ...` line):
#   control    baseline vs baseline must PASS (proves the harness itself works)
#   mutant     baseline vs a build with one digit altered must FAIL, or the
#              check is decoration and the candidate result means nothing
#   candidate  baseline vs the build under test
#
# Needs: reprocheck (https://github.com/mazze93/reprocheck, v0.1.1), python3.
# Fixtures are synthetic. NOTE: a throwaway HOME does not redirect state on macOS;
# safety rests on every case being --session-diff (see run_cli.py docstring).
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ "${1:-}" == limits ]]; then
  python3 -I "$here/run_cli.py" limits
  exit 0
fi

[[ $# -eq 1 ]] || { echo "usage: check.sh <candidate-binary> | limits" >&2; exit 2; }
candidate="$1"
baseline="${CS_BASELINE_BIN:-}"
[[ -x "$baseline" ]]  || { echo "CS_BASELINE_BIN must name an executable baseline build" >&2; exit 2; }
[[ -x "$candidate" ]] || { echo "candidate is not executable: $candidate" >&2; exit 2; }

rp="${REPROCHECK:-$(command -v reprocheck || echo "$HOME/.local/bin/reprocheck")}"
[[ -x "$rp" ]] || { echo "reprocheck not found (set REPROCHECK or install v0.1.1)" >&2; exit 2; }

scratch="$(mktemp -d)"
trap 'rm -rf "$scratch"' EXIT

verify() {  # verify <candidate-bin> -> reprocheck exit code, report to $scratch/report.json
  local rc=0
  CS_BASELINE_BIN="$baseline" CS_CANDIDATE_BIN="$1" \
    "$rp" verify "$here/reprocheck.toml" --offline >"$scratch/report.json" 2>"$scratch/stderr.txt" || rc=$?
  return "$rc"
}

# Mutant: the baseline with one digit changed in its stdout. Exit code is kept.
cat >"$scratch/mutant" <<EOF
#!/bin/sh
out="\$("$baseline" "\$@")"; rc=\$?
printf '%s\n' "\$out" | sed 's/0\.600000/0.600001/'
exit \$rc
EOF
chmod +x "$scratch/mutant"

rc=0; verify "$baseline" || rc=$?
if [[ $rc -ne 0 ]]; then
  echo "STAGE control: FAIL (exit $rc) — baseline disagrees with itself; harness broken"
  cat "$scratch/stderr.txt" >&2; exit 1
fi
echo "STAGE control: pass (baseline == baseline)"

rc=0; verify "$scratch/mutant" || rc=$?
if [[ $rc -ne 1 ]]; then
  echo "STAGE mutant: SURVIVED (exit $rc, expected 1) — this check cannot detect drift"
  exit 1
fi
echo "STAGE mutant: killed (exit 1 as required)"

rc=0; verify "$candidate" || rc=$?
case $rc in
  0) echo "STAGE candidate: PASS — identical to baseline on all cases"; exit 0 ;;
  1) echo "STAGE candidate: DIFFERS — see report"; cp "$scratch/report.json" "$here/last-report.json"
     echo "report written to $here/last-report.json" >&2; exit 1 ;;
  *) echo "STAGE candidate: ERROR (exit $rc)"; cat "$scratch/stderr.txt" >&2; exit 2 ;;
esac
