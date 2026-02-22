#!/usr/bin/env bash
#
# scan_models.sh – recursively scan a directory tree for files matching a
# supplied glob pattern with optional minimum/maximum size constraints. Emits a
# JSON array with a generated label and the full path, suitable for use in a
# sweep configuration.
#
# This script replaces scan_draft_models.sh and scan_target_models.sh. The
# original helpers remain as thin wrappers for backwards compatibility.  See
# their headers for default size values.

set -euo pipefail

pattern=""
basedir="."
min_size=""
max_size=""

usage() {
    cat <<'USAGE' >&2
Usage: $0 [OPTIONS] PATTERN [BASEDIR]

Scan for files under BASEDIR (defaults to current directory) matching the
case-insensitive glob PATTERN.  The pattern argument is mandatory.  Size
limits may be specified with the following options:

    --min-size SIZE    include only files larger than SIZE (find syntax)
    --max-size SIZE    include only files smaller than SIZE (find syntax)

When neither option is given there is no size filtering.  You may provide
both options to restrict files to a range.

Examples:
  $0 --max-size 2G qwen3*.gguf             # same as old scan_draft_models
  $0 --min-size 5G qwen3*.gguf              # same as old scan_target_models
  $0 --min-size 1G --max-size 4G "*.bin" /data

SIZE accepts GNU find format (500M, 2G, 1k, etc.).
USAGE
}

# parse options
while [[ $# -gt 0 ]]; do
    case "$1" in
        -h|--help)
            usage
            exit 0
            ;;
        --min-size)
            if [[ $# -lt 2 ]]; then
                echo "Error: missing argument for --min-size" >&2
                usage
                exit 1
            fi
            min_size="$2"
            shift 2
            ;;
        --max-size)
            if [[ $# -lt 2 ]]; then
                echo "Error: missing argument for --max-size" >&2
                usage
                exit 1
            fi
            max_size="$2"
            shift 2
            ;;
        --)
            shift
            break
            ;;
        -*)
            echo "Unknown option: $1" >&2
            usage
            exit 1
            ;;
        *)
            break
            ;;
    esac
done

# collect positional args
if [[ $# -ge 1 ]]; then
    pattern="$1"
    shift
fi
if [[ $# -ge 1 ]]; then
    basedir="$1"
    shift
fi

# validate
if [[ -z $pattern ]]; then
    echo "Error: PATTERN is required" >&2
    usage
    exit 1
fi

if [[ ! -d "$basedir" ]]; then
    echo "Error: directory '$basedir' does not exist" >&2
    exit 1
fi

# build find command components
find_cmd=(find "$basedir" -type f -iname "$pattern")
if [[ -n $min_size ]]; then
    find_cmd+=( -size +${min_size} )
fi
if [[ -n $max_size ]]; then
    find_cmd+=( -size -${max_size} )
fi

# start JSON output
printf '['
first=1

# iterate results
"${find_cmd[@]}" -print0 | while IFS= read -r -d '' file; do
    base=$(basename "$file")
    label=${base%.*}
    label=${label//[^A-Za-z0-9]/_}

    if (( first )); then
        first=0
    else
        printf ','
    fi

    printf '{"label":"%s","path":"%s"}' \
           "$label" "$(realpath -- "$file")"

done

printf ']\n'
