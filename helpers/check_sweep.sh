#!/usr/bin/env bash
set -euo pipefail

# Check a llama benchmark config JSON for validity:
#   - All model paths (targets + drafts) must be readable and > 1MB
#   - .settings.llama_bin must exist and be executable
#   - .settings.port must not already be in use

CONFIG="${1:?Usage: $0 <config.json>}"

if [[ ! -r "$CONFIG" ]]; then
  echo "ERROR: Cannot read config file: $CONFIG"
  exit 1
fi

errors=0
MIN_SIZE=$((1024 * 1024))  # 1 MB

# --- Check llama_bin executable ---
llama_bin=$(jq -r '.settings.llama_bin' "$CONFIG")
if [[ -z "$llama_bin" || "$llama_bin" == "null" ]]; then
  echo "FAIL: .settings.llama_bin is not set"
  ((errors++))
elif [[ ! -f "$llama_bin" ]]; then
  echo "FAIL: llama_bin not found: $llama_bin"
  ((errors++))
elif [[ ! -x "$llama_bin" ]]; then
  echo "FAIL: llama_bin is not executable: $llama_bin"
  ((errors++))
else
  echo "OK:   llama_bin exists and is executable: $llama_bin"
fi

# --- Check port is free ---
port=$(jq -r '.settings.port' "$CONFIG")
if [[ -z "$port" || "$port" == "null" ]]; then
  echo "FAIL: .settings.port is not set"
  ((errors++))
elif ss -tlnH 2>/dev/null | awk '{print $4}' | grep -qE "[:.]${port}$"; then
  echo "FAIL: port $port is already in use"
  ((errors++))
else
  echo "OK:   port $port is free"
fi

# --- Check all model paths (targets + drafts) ---
check_model_path() {
  local section="$1" label="$2" path="$3"

  if [[ ! -e "$path" ]]; then
    echo "FAIL: [$section] $label — file not found: $path"
    ((errors++))
    return
  fi

  if [[ ! -r "$path" ]]; then
    echo "FAIL: [$section] $label — file not readable: $path"
    ((errors++))
    return
  fi

  local size
  size=$(stat -c '%s' "$path" 2>/dev/null || stat -f '%z' "$path" 2>/dev/null || echo 0)
  if (( size <= MIN_SIZE )); then
    echo "FAIL: [$section] $label — file size ${size} bytes is not larger than 1MB: $path"
    ((errors++))
    return
  fi

  # format size: show in GB for .gguf files, otherwise bytes
  local display
  if [[ "$path" == *.gguf ]]; then
    # convert to gigabytes with 2 decimal places
    display=$(awk -v sz=$size 'BEGIN {printf "%.2f GB", sz/1024/1024/1024}')
  else
    display="${size} bytes"
  fi

  echo "OK:   [$section] $label — readable, ${display}"
}

for section in targets drafts; do
  count=$(jq -r ".${section} | length" "$CONFIG")
  for (( i = 0; i < count; i++ )); do
    label=$(jq -r ".${section}[$i].label" "$CONFIG")
    path=$(jq -r ".${section}[$i].path" "$CONFIG")
    check_model_path "$section" "$label" "$path"
  done
done

# --- Summary ---
echo ""
if (( errors > 0 )); then
  echo "RESULT: $errors error(s) found."
  exit 1
fi

echo "RESULT: All checks passed."
exit 0


