#!/usr/bin/env bash
#
# extract_changelog_section.sh — print the CHANGELOG body for a given tag.
#
# Reads CHANGELOG.md (or the file at $CHANGELOG, if set) and writes the body
# of the first section whose header matches "## [<tag>]" to stdout, excluding
# the header line itself and stopping at the next "## [" header. Exits 0 on
# a match, 1 if no matching section exists, 2 on bad input.
#
# Conventions this script enforces:
#   - A version tag maps to a CHANGELOG heading of the form "## [v0.4.0]",
#     with or without an "—" suffix. Date and other suffix content on the
#     header line are ignored.
#   - The leading "v" is optional in either the tag argument or the heading.
#
# Used by .github/workflows/release.yml to populate the GitHub Release body
# from the CHANGELOG, so there is a single source of truth and every future
# release follows the same path.

set -euo pipefail

usage() {
    cat <<USAGE >&2
Usage: $0 <tag>
  <tag>   release tag, e.g. "v0.4.0" (leading "v" optional)

Environment:
  CHANGELOG  path to the changelog file (default: CHANGELOG.md in the repo root
             containing this script)
USAGE
}

if [[ $# -ne 1 ]]; then
    usage
    exit 2
fi

tag="$1"

if [[ -z "${tag}" ]]; then
    usage
    exit 2
fi

# Normalize: strip leading "v" so we match either form on both sides.
version="${tag#v}"

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "${script_dir}/../.." && pwd)"
changelog="${CHANGELOG:-${repo_root}/CHANGELOG.md}"

if [[ ! -f "${changelog}" ]]; then
    echo "changelog not found: ${changelog}" >&2
    exit 2
fi

awk -v target="${version}" '
    /^## \[/ {
        if (in_section) { exit }
        # Portable awk: match "## [X.Y.Z..." then split out the bracketed label.
        line = $0
        sub(/^## \[/, "", line)
        # "line" is now "X.Y.Z]... rest" — chop at the first "]".
        cpos = index(line, "]")
        if (cpos == 0) { next }
        label = substr(line, 1, cpos - 1)
        # Strip leading "v" from the label for comparison.
        norm_label = label
        if (substr(norm_label, 1, 1) == "v") norm_label = substr(norm_label, 2)
        if (norm_label == target) {
            in_section = 1
            next
        }
    }

    in_section { print }
' "${changelog}" > /tmp/__changelog_section.$$ || true

if ! grep -q '[^[:space:]]' /tmp/__changelog_section.$$; then
    rm -f /tmp/__changelog_section.$$
    echo "no CHANGELOG section matches tag ${tag}" >&2
    exit 1
fi

# Trim leading / trailing blank lines but keep internal spacing.
awk '
    NR == 1 && $0 ~ /^[[:space:]]*$/ { blank_leading = 1; next }
    blank_leading && $0 ~ /^[[:space:]]*$/ { next }
    { blank_leading = 0; buffer[++n] = $0 }
    END {
        last = n
        while (last > 0 && buffer[last] ~ /^[[:space:]]*$/) last--
        for (i = 1; i <= last; i++) print buffer[i]
    }
' /tmp/__changelog_section.$$

rm -f /tmp/__changelog_section.$$
