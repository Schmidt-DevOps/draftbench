#!/usr/bin/env bash
#
# scan_draft_models.sh – recursively scan a directory tree for files matching a
# supplied glob pattern and smaller than a configurable maximum size
# (default 2G). Emits a JSON array with a generated label and the full path.

set -euo pipefail

# default values
pattern=""
basedir="."
max_size="2G"

usage() {
    cat <<'USAGE' >&2
Usage: $0 PATTERN [BASEDIR] [MAX_SIZE]

Scan for files under BASEDIR (defaults to current directory) matching the
case-insensitive glob PATTERN and smaller than MAX_SIZE (default 2G). PATTERN
is mandatory; for example, 'qwen3*.gguf'.

Outputs a JSON array with objects containing a generated label and the
absolute path. The result is meant to be copy‑pasted into a sweep
configuration as needed.

Examples:
  $0 qwen3*.gguf             # scan current dir, max 2G
  $0 "*.bin" /data 500M     # scan /data for .bin files <500M

MAX_SIZE uses GNU find format (e.g. 500M, 2G, 1k).
USAGE
}

if [[ $# -gt 0 && ( $1 == "-h" || $1 == "--help" ) ]]; then
    usage
    exit 0
fi

# collect positional args
if [[ $# -ge 1 ]]; then
    pattern="$1"
    shift
fi
if [[ $# -ge 1 ]]; then
    basedir="$1"
    shift
fi
if [[ $# -ge 1 ]]; then
    max_size="$1"
    shift
fi

# validate mandatory pattern
if [[ -z $pattern ]]; then
    echo "Error: PATTERN is required" >&2
    usage
    exit 1
fi

# ensure basedir exists
if [[ ! -d "$basedir" ]]; then
    echo "Error: directory '$basedir' does not exist" >&2
    exit 1
fi

# start the JSON array
printf '['

first=1

# find files matching pattern and size, then process each
find "$basedir" -type f -iname "$pattern" -size -${max_size} \
    -print0 | while IFS= read -r -d '' file; do
    # generate a label from the basename (remove extension,
    # replace non‑alnum with underscores)
    base=$(basename "$file")
    label=${base%.*}                # strip final extension
    label=${label//[^A-Za-z0-9]/_}  # sanitize

    # comma if not the first element
    if (( first )); then
        first=0
    else
        printf ','
    fi

    # output object
    printf '{"label":"%s","path":"%s"}' \
           "$label" "$(realpath -- "$file")"
done

# close array and newline
printf ']\n'


