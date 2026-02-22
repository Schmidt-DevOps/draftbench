#!/usr/bin/env bash
#
# scan-qwen.sh – recursively look for “*qwen3*.gguf” files under a
# configurable maximum size (defaults to 2G) and emit a JSON array with
# a generated label and the full path.

set -euo pipefail

if [[ $# -gt 0 && ( $1 == "-h" || $1 == "--help" ) ]]; then
    cat <<'USAGE' >&2
Usage: $0 [MAX_SIZE]

Recursively scan for files matching '*qwen3*.gguf' smaller than MAX_SIZE
(default 2G). Outputs a JSON array with objects containing a label and the
absolute path of each match.

MAX_SIZE should be specified in the same format used by GNU find (e.g. 500M,
2G, 1k).
USAGE
    exit 0
fi

# start the JSON array
printf '['

first=1
# parse optional max size argument (like 2G, 500M)
max_size="2G"
if [[ $# -ge 1 && $1 != "-h" && $1 != "--help" ]]; then
    max_size="$1"
fi

# find files matching pattern and size, then process each
find . -type f -iname '*qwen3*.gguf' -size -${max_size} \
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


