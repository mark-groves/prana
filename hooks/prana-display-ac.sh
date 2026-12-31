#!/usr/bin/env bash
# Opt-in AC / battery refresh-rate & VRR helper (never requires root).
#
# Usage:
#   prana-display-ac.sh [auto|ac|battery] [--dry-run]
#
# Thin compatibility shim delegating natively to `prana display ac-switch`
# (zero jq/awk dependencies; reads Omarchy monitor settings read-only).

set -euo pipefail

mode="auto"
dry_run=0

while (( $# > 0 )); do
  case "$1" in
    auto|ac|battery)
      mode="$1"
      shift
      ;;
    --dry-run)
      dry_run=1
      shift
      ;;
    -h|--help)
      printf 'Usage: %s [auto|ac|battery] [--dry-run]\n' "$0"
      exit 0
      ;;
    *)
      printf 'prana-display-ac: unexpected argument %q\n' "$1" >&2
      exit 2
      ;;
  esac
done

prana_bin="${PRANA_BIN:-prana}"
output="${PRANA_DISPLAY_OUTPUT:-auto}"
ac_hz="${PRANA_AC_HZ:-auto}"
battery_hz="${PRANA_BATTERY_HZ:-60}"

if [[ "${output}" != "auto" && ( ! "${output}" =~ ^[A-Za-z0-9_][A-Za-z0-9._-]*$ || "${output}" == *".."* ) ]]; then
  printf 'prana-display-ac: invalid display output %q\n' "${output}" >&2
  exit 2
fi
if [[ "${ac_hz}" != "auto" && ! "${ac_hz}" =~ ^[0-9]+$ ]]; then
  printf 'prana-display-ac: invalid AC refresh rate %q\n' "${ac_hz}" >&2
  exit 2
fi
if [[ ! "${battery_hz}" =~ ^[0-9]+$ ]]; then
  printf 'prana-display-ac: invalid battery refresh rate %q\n' "${battery_hz}" >&2
  exit 2
fi

if ! command -v "${prana_bin}" >/dev/null 2>&1; then
  printf 'prana-display-ac: %s not found; skipping\n' "${prana_bin}" >&2
  exit 0
fi

args=("${mode}" "--output" "${output}" "--ac-hz" "${ac_hz}" "--battery-hz" "${battery_hz}")
if (( dry_run == 1 )); then
  args+=("--dry-run")
fi

exec "${prana_bin}" display ac-switch "${args[@]}"
