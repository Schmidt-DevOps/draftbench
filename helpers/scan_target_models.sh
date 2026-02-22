#!/usr/bin/env bash
#
# scan_target_models.sh – recursively scan a directory tree for files matching a
# supplied glob pattern and larger than a configurable minimum size
# (default 5G). Emits a JSON array with a generated label and the full path.

set -euo pipefail

# defaults
pattern=""
basedir="."
min_size="5G"

usage() {
    cat <<'USAGE' >&2
Usage: $0 PATTERN [BASEDIR] [MIN_SIZE]

Scan for files under BASEDIR (defaults to current directory) matching the
case-insensitive glob PATTERN and larger than MIN_SIZE (default 5G). PATTERN
is mandatory, e.g. 'qwen3*.gguf'.

Outputs a JSON array containing a label and absolute path for each hit; the
output is convenient for copy‑pasting into a sweep configuration.

Examples:
  $0 qwen3*.gguf            # look in current dir, min 5G
  $0 "*.gguf" /models 10G  # base /models, files ≥10G

MIN_SIZE uses GNU find syntax (500M, 2G, 1k, etc.).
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
    min_size="$1"
    shift
fi

# validate pattern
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
find "$basedir" -type f -iname "$pattern" -size +${min_size} \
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


