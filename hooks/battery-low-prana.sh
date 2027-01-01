#!/usr/bin/env bash
# Opt-in drop-in hook for ~/.config/omarchy/hooks/battery-low.d/
# Invoked by: omarchy-hook battery-low <percentage>
#
# Thin compatibility shim delegating natively to `prana hook battery-low`
# (zero jq/awk dependencies; never modifies /usr/share/omarchy/).

set -euo pipefail

level="unknown"
dry_run=0
seen_level=0

while (( $# > 0 )); do
  case "$1" in
    --dry-run)
      dry_run=1
      shift
      ;;
    -h|--help)
      printf 'Usage: %s [percentage|unknown] [--dry-run]\n' "$0"
      exit 0
      ;;
    *)
      if (( seen_level == 0 )); then
        level="$1"
        seen_level=1
        shift
      else
        printf 'battery-low-prana: unexpected argument %q\n' "$1" >&2
        exit 2
      fi
      ;;
  esac
done

if [[ "${level}" != "unknown" && ! "${level}" =~ ^[0-9]{1,3}$ ]]; then
  printf 'battery-low-prana: invalid battery level %q\n' "${level}" >&2
  exit 2
fi

prana_bin="${PRANA_BIN:-prana}"
output="${PRANA_DISPLAY_OUTPUT:-auto}"

if [[ "${output}" != "auto" && ( ! "${output}" =~ ^[A-Za-z0-9_][A-Za-z0-9._-]*$ || "${output}" == *".."* ) ]]; then
  printf 'battery-low-prana: invalid display output %q\n' "${output}" >&2
  exit 2
fi

if ! command -v "${prana_bin}" >/dev/null 2>&1; then
  printf 'battery-low-prana: %s not found; skipping\n' "${prana_bin}" >&2
  exit 0
fi

args=("${level}" "--output" "${output}")
if [[ -n "${PRANA_BUNDLE_ROOT:-}" ]]; then
  args+=("--bundle-root" "${PRANA_BUNDLE_ROOT}")
fi
if (( dry_run == 1 )); then
  args+=("--dry-run")
fi

exec "${prana_bin}" hook battery-low "${args[@]}"
