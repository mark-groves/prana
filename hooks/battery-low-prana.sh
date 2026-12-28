#!/usr/bin/env bash
# Opt-in drop-in hook for ~/.config/omarchy/hooks/battery-low.d/
# Invoked by: omarchy-hook battery-low <percentage>
#
# Actions (best-effort, zero root required when udev rules are installed):
#   1. Switch to quiet / power-saver preset (respecting powerprofilesctl if active).
#   2. Drop eDP-1 refresh rate to 60Hz via hyprctl (preserving Omarchy monitor settings).
#   3. Write a redacted `prana bundle` for post-hoc battery drain diagnosis.
#   4. Send a desktop notification via `omarchy-notification-send` (strict argv).

set -euo pipefail

level="${1:-unknown}"
if [[ "${level}" != "unknown" && ! "${level}" =~ ^[0-9]{1,3}$ ]]; then
  printf 'battery-low-prana: invalid battery level %q\n' "${level}" >&2
  exit 2
fi

prana_bin="${PRANA_BIN:-prana}"
output="${PRANA_DISPLAY_OUTPUT:-eDP-1}"
state_home="${XDG_STATE_HOME:-${HOME}/.local/state}"
bundle_root="${PRANA_BUNDLE_ROOT:-${state_home}/prana/bundles}"
monitor_settings="${state_home}/omarchy/monitors/settings"
has_prana=0
if command -v "${prana_bin}" >/dev/null 2>&1; then
  has_prana=1
fi

if [[ ! "${output}" =~ ^[A-Za-z0-9._-]+$ ]]; then
  printf 'battery-low-prana: invalid display output %q\n' "${output}" >&2
  exit 2
fi

applied_actions=()

# 1. Power preset: respect powerprofilesctl / Omarchy saved state if active.
ppd_active=0
if [[ "${PRANA_BATTERY_HOOK_NO_PPD:-0}" != "1" ]] && command -v powerprofilesctl >/dev/null 2>&1; then
  if powerprofilesctl get >/dev/null 2>&1; then
    ppd_active=1
    if command -v omarchy-powerprofiles-set >/dev/null 2>&1; then
      if omarchy-powerprofiles-set battery power-saver >/dev/null 2>&1; then
        applied_actions+=("ppd=power-saver")
      fi
    elif powerprofilesctl set power-saver >/dev/null 2>&1; then
      applied_actions+=("ppd=power-saver")
    fi
  fi
fi

if (( has_prana == 1 )); then
  if "${prana_bin}" ctl preset quiet --json >/dev/null 2>&1; then
    applied_actions+=("preset=quiet")
  elif (( ppd_active == 0 )); then
    applied_actions+=("preset=skipped")
  fi
fi

# 2. Drop eDP-1 to 60Hz via hyprctl while honoring Omarchy monitor settings.
if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] && command -v hyprctl >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
  mon_json="$(hyprctl monitors -j 2>/dev/null || true)"
  if [[ -n "${mon_json}" ]]; then
    mapfile -t mon_fields < <(
      printf '%s' "${mon_json}" | jq -r --arg out "${output}" '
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
              capture("^(?<res>[0-9]+x[0-9]+)@(?<hz>[0-9]+(?:\\.[0-9]+)?)Hz$") |
              select(((.hz | tonumber) + 0.5 | floor) == 60) |
              .res + "@" + .hz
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

    if [[ -n "${target_mode:-}" && "${target_mode}" =~ ^[0-9]+x[0-9]+@[0-9]+([.][0-9]+)?$ ]]; then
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

      if [[ "${final_pos}" =~ ^-?[0-9]+x-?[0-9]+$ ]] \
        && [[ "${final_scale}" =~ ^[0-9]+([.][0-9]+)?$ ]] \
        && [[ "${final_transform}" =~ ^[0-7]$ ]]; then
        rule="${output},${target_mode},${final_pos},${final_scale}"
        if [[ "${final_transform}" != "0" ]]; then
          rule="${rule},transform,${final_transform}"
        fi
        if hyprctl keyword monitor "${rule}" >/dev/null 2>&1; then
          applied_actions+=("${output}=60Hz")
        fi
      fi
    fi
  fi
fi

# 3. Write a redacted prana diagnostic bundle (no serials or GPU UUIDs).
bundle_dir=""
if (( has_prana == 1 )); then
  ts="$(date -u +%Y%m%dT%H%M%SZ)"
  candidate="${bundle_root}/battery-low-${ts}"
  (
    umask 077
    mkdir -p "${bundle_root}"
  ) 2>/dev/null || true
  if "${prana_bin}" bundle --out "${candidate}" --json >/dev/null 2>&1; then
    bundle_dir="${candidate}"
    applied_actions+=("bundle=saved")
  fi
fi

# 4. Notify via omarchy-notification-send using strict argv and plain-text body.
if command -v omarchy-notification-send >/dev/null 2>&1; then
  urgency="normal"
  if [[ "${level}" =~ ^[0-9]+$ ]] && (( 10#${level} <= 10 )); then
    urgency="critical"
  fi
  headline="Prana low battery (${level}%)"
  if (( ${#applied_actions[@]} > 0 )); then
    summary="$(IFS=', '; printf '%s' "${applied_actions[*]}")"
  else
    summary="No changes applied"
  fi
  body="Actions: ${summary}"
  if [[ -n "${bundle_dir}" ]]; then
    body="${body} | Bundle: ${bundle_dir}"
  fi
  omarchy-notification-send \
    --app-name prana \
    -g $'\U000F008E' \
    -u "${urgency}" \
    -i battery-caution \
    --body-text "${body}" \
    "${headline}" >/dev/null 2>&1 || true
fi
