#!/usr/bin/env bash
# Opt-in AC / battery refresh-rate & VRR helper for eDP-1 (never requires root).
#
# Usage:
#   prana-display-ac.sh [auto|ac|battery] [--dry-run]
#
# Behavior:
#   - battery: sets eDP-1 to 60Hz (if advertised) and misc:vrr 0
#   - ac:      sets eDP-1 to 165Hz (if advertised) and misc:vrr 2 (fullscreen only)
#   - auto:    detects Mains online state from /sys/class/power_supply/*
#
# Always honors saved position, scale, and transform from
# $XDG_STATE_HOME/omarchy/monitors/settings (read-only; never overwrites it).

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

output="${PRANA_DISPLAY_OUTPUT:-eDP-1}"
battery_hz="${PRANA_BATTERY_HZ:-60}"
ac_hz="${PRANA_AC_HZ:-165}"
state_home="${XDG_STATE_HOME:-${HOME}/.local/state}"
monitor_settings="${state_home}/omarchy/monitors/settings"
power_supply_dir="${PRANA_POWER_SUPPLY_DIR:-/sys/class/power_supply}"

if [[ ! "${output}" =~ ^[A-Za-z0-9._-]+$ ]]; then
  printf 'prana-display-ac: invalid display output %q\n' "${output}" >&2
  exit 2
fi
if [[ ! "${battery_hz}" =~ ^[0-9]+$ || ! "${ac_hz}" =~ ^[0-9]+$ ]]; then
  printf 'prana-display-ac: invalid refresh rate\n' >&2
  exit 2
fi

if [[ "${mode}" == "auto" ]]; then
  ac_online=0
  if [[ -r "${power_supply_dir}/ADP0/online" ]]; then
    if [[ "$(<"${power_supply_dir}/ADP0/online")" == "1" ]]; then
      ac_online=1
    fi
  elif [[ -d "${power_supply_dir}" ]]; then
    for supply in "${power_supply_dir}"/*; do
      [[ -r "${supply}/type" && -r "${supply}/online" ]] || continue
      if [[ "$(<"${supply}/type")" == "Mains" && "$(<"${supply}/online")" == "1" ]]; then
        ac_online=1
        break
      fi
    done
  fi
  if (( ac_online == 1 )); then
    mode="ac"
  else
    mode="battery"
  fi
fi

if [[ "${mode}" == "ac" ]]; then
  target_hz="${ac_hz}"
  target_vrr="2"
else
  target_hz="${battery_hz}"
  target_vrr="0"
fi

if [[ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
  exit 0
fi
if ! command -v hyprctl >/dev/null 2>&1 || ! command -v jq >/dev/null 2>&1; then
  exit 0
fi

mon_json="$(hyprctl monitors -j 2>/dev/null || true)"
if [[ -z "${mon_json}" ]]; then
  exit 0
fi

mapfile -t mon_fields < <(
  printf '%s' "${mon_json}" | jq -r --arg out "${output}" --argjson hz "${target_hz}" '
    first(.[] | select(.name == $out)) // empty |
    [
      ((.description // "") | gsub("[\r\n\t]"; " ")),
      (.x // 0 | tostring),
      (.y // 0 | tostring),
      (.scale // 1 | tostring),
      (.transform // 0 | tostring),
      (
        (.width // 0 | tostring) as $w |
        (.height // 0 | tostring) as $h |
        first(
          (.availableModes // [])[] |
          select(startswith($w + "x" + $h + "@")) |
          capture("^(?<res>[0-9]+x[0-9]+)@(?<rate>[0-9]+(?:\\.[0-9]+)?)Hz$") |
          select(((.rate | tonumber) + 0.5 | floor) == $hz) |
          .res + "@" + .rate
        ) // ""
      )
    ] | .[]
  ' 2>/dev/null || true
)
mon_desc="${mon_fields[0]:-}"
mon_x="${mon_fields[1]:-0}"
mon_y="${mon_fields[2]:-0}"
mon_scale="${mon_fields[3]:-1}"
mon_transform="${mon_fields[4]:-0}"
target_mode="${mon_fields[5]:-}"

if [[ -z "${target_mode:-}" || ! "${target_mode}" =~ ^[0-9]+x[0-9]+@[0-9]+([.][0-9]+)?$ ]]; then
  exit 0
fi

saved_pos=""
saved_scale=""
saved_transform=""
if [[ -r "${monitor_settings}" && -n "${mon_desc:-}" ]] && command -v awk >/dev/null 2>&1; then
  mapfile -t saved_fields < <(
    awk -F'\t' -v id="${mon_desc}" '
      NF >= 4 && $NF == id {
        pos = $2
        scale = $3
        tf = (NF >= 5 ? $4 : "")
      }
      END {
        print pos
        print scale
        print tf
      }
    ' "${monitor_settings}" 2>/dev/null || true
  )
  saved_pos="${saved_fields[0]:-}"
  saved_scale="${saved_fields[1]:-}"
  saved_transform="${saved_fields[2]:-}"
fi

final_pos="${saved_pos:-${mon_x}x${mon_y}}"
final_scale="${saved_scale:-${mon_scale}}"
final_transform="${saved_transform:-${mon_transform}}"

if [[ ! "${final_pos}" =~ ^-?[0-9]+x-?[0-9]+$ ]] \
  || [[ ! "${final_scale}" =~ ^[0-9]+([.][0-9]+)?$ ]] \
  || [[ ! "${final_transform}" =~ ^[0-7]$ ]]; then
  printf 'prana-display-ac: refusing unsafe monitor setting\n' >&2
  exit 2
fi

rule="${output},${target_mode},${final_pos},${final_scale}"
if [[ "${final_transform}" != "0" ]]; then
  rule="${rule},transform,${final_transform}"
fi

if (( dry_run == 1 )); then
  printf 'mode=%s\n' "${mode}"
  printf 'hyprctl keyword monitor %q\n' "${rule}"
  printf 'hyprctl keyword misc:vrr %q\n' "${target_vrr}"
  exit 0
fi

hyprctl keyword monitor "${rule}" >/dev/null
hyprctl keyword misc:vrr "${target_vrr}" >/dev/null
