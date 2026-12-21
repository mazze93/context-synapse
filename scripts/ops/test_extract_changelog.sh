#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
script="${root}/scripts/release/extract_changelog_section.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "${tmp}"' EXIT
export CHANGELOG="${tmp}/CHANGELOG.md"

printf '%s\n' '# Changelog' '' '## [v2.0.0] — date' '' 'first' '' 'second' '' \
  '## [1.0.0]' 'old' '## [v0.9.0]' '' '## [v0.8.0]' 'last' > "${CHANGELOG}"

expect() {
  local tag="$1" want_status="$2" want="$3" got status=0
  got="$("${script}" "${tag}" 2>/dev/null)" || status=$?
  if [[ "${status}" != "${want_status}" || "${got}" != "${want}" ]]; then
    echo "FAIL ${tag}: status=${status} output=${got}" >&2
    exit 1
  fi
}

expect v2.0.0 0 $'first\n\nsecond'
expect 2.0.0 0 $'first\n\nsecond'
expect v1.0.0 0 old
expect v0.8.0 0 last
expect v0.9.0 1 ''
expect v9.9.9 1 ''
echo "extract_changelog_section: all cases passed"
