#!/usr/bin/env bash
set -euo pipefail

# Smoke-test a compiled prana binary against an empty synthetic sysroot.
# Usage: scripts/smoke-test.sh <binary-path> [--dist <staged-dist-dir>]

if [[ $# -lt 1 ]]; then
  echo "Usage: $0 <binary-path> [--dist <staged-dist-dir>]" >&2
  exit 2
fi

bin="$1"
shift
dist_dir=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --dist)
      if [[ $# -lt 2 || -z "$2" ]]; then
        echo "Usage: $0 <binary-path> [--dist <staged-dist-dir>]" >&2
        exit 2
      fi
      dist_dir="$2"
      shift 2
      ;;
    *)
      echo "Unknown argument: $1" >&2
      exit 2
      ;;
  esac
done

test -x "$bin" || { echo "Binary not executable: $bin" >&2; exit 1; }

pkg_ver="$(sed -n 's/^[[:space:]]*version:[[:space:]]*"\([^"]*\)".*/\1/p' package.blood | head -n 1)"
bin_ver="$("$bin" --version | awk '{print $NF}')"
test -n "$pkg_ver"
test "$bin_ver" = "$pkg_ver" || { echo "Binary version (${bin_ver}) != package.blood (${pkg_ver})" >&2; exit 1; }

"$bin" --version
"$bin" --help >/dev/null
"$bin" fw --help >/dev/null

tmp_root="$(mktemp -d)"
trap 'rm -rf "$tmp_root"' EXIT

"$bin" completions bash > "$tmp_root/prana.bash" && test -s "$tmp_root/prana.bash"
"$bin" completions zsh > "$tmp_root/_prana" && test -s "$tmp_root/_prana"
"$bin" completions fish > "$tmp_root/prana.fish" && test -s "$tmp_root/prana.fish"

rc=0
"$bin" doctor --json --sysroot "$tmp_root" > "$tmp_root/doctor.json" || rc=$?
test "$rc" -eq 1
jq -e '.dmi.status == "missing" and .esrt.status == "missing"' "$tmp_root/doctor.json" >/dev/null

rc=0
"$bin" status --json --sysroot "$tmp_root" > "$tmp_root/status.json" || rc=$?
test "$rc" -eq 1
jq -e '.schema_version == 2 and .ok == false' "$tmp_root/status.json" >/dev/null

rc=0
"$bin" explain --json --sysroot "$tmp_root" > "$tmp_root/explain.json" || rc=$?
test "$rc" -eq 1
jq -e '.schema_version == 2 and (.chains | type == "array")' "$tmp_root/explain.json" >/dev/null

"$bin" tables --json --sysroot "$tmp_root" > "$tmp_root/tables.json"
jq -e '.smbios_status == "missing"' "$tmp_root/tables.json" >/dev/null

"$bin" security --json --sysroot "$tmp_root" > "$tmp_root/security.json"
jq -e '.schema_version == 2 and .ok == true and .posture_level == "basic"' "$tmp_root/security.json" >/dev/null

"$bin" passport --json --sysroot "$tmp_root" > "$tmp_root/passport.json"
jq -e '.schema_version == 2 and .ok == true and .redaction_verified == true' "$tmp_root/passport.json" >/dev/null

"$bin" passport --markdown --sysroot "$tmp_root" > "$tmp_root/passport.md"
grep -q "Hardware Passport" "$tmp_root/passport.md"

"$bin" ctl udev-rules --sysroot "$tmp_root" --json > "$tmp_root/udev.json"
jq -e '.schema_version == 2 and (.rules | contains("chgrp wheel -- "))' "$tmp_root/udev.json" >/dev/null

"$bin" ctl auto-power-rules --sysroot "$tmp_root" --json > "$tmp_root/auto-power.json"
jq -e '.schema_version == 2 and .ac_preset == "balanced" and .battery_preset == "quiet"' "$tmp_root/auto-power.json" >/dev/null

printf '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18"}}\n{"jsonrpc":"2.0","id":2,"method":"tools/list","params":{}}\n{"jsonrpc":"2.0","id":3,"method":"resources/list","params":{}}\n{"jsonrpc":"2.0","id":4,"method":"prompts/list","params":{}}\n' \
  | "$bin" mcp --sysroot "$tmp_root" > "$tmp_root/mcp.jsonl"
test "$(wc -l < "$tmp_root/mcp.jsonl")" -eq 4
sed -n '1p' "$tmp_root/mcp.jsonl" | jq -e --arg ver "$pkg_ver" '.result.serverInfo.name == "prana" and .result.serverInfo.version == $ver and .result.protocolVersion == "2025-06-18" and .result.capabilities.resources.subscribe == true' >/dev/null
sed -n '2p' "$tmp_root/mcp.jsonl" | jq -e '(.result.tools | length) == 20 and ([.result.tools[].name] | index("prana_plan_tier2") != null) and ([.result.tools[].name] | index("prana_probe_burst") != null) and ([.result.tools[].name] | index("prana_policy_explain") != null) and ([.result.tools[].name] | index("prana_security") != null) and ([.result.tools[].name] | index("prana_history") != null) and ((.result.tools[] | select(.name == "prana_status") | .outputSchema.type) == "object") and ((.result.tools[] | select(.name == "prana_security") | .outputSchema.type) == "object") and ((.result.tools[] | select(.name == "prana_history") | .outputSchema.type) == "object")' >/dev/null
sed -n '3p' "$tmp_root/mcp.jsonl" | jq -e '(.result.resources | length) == 5 and ([.result.resources[].uri] | index("prana://status") != null) and ([.result.resources[].uri] | index("prana://daemon/leases") != null) and ([.result.resources[].uri] | index("prana://history/summary") != null)' >/dev/null
sed -n '4p' "$tmp_root/mcp.jsonl" | jq -e '(.result.prompts | length) == 5 and ([.result.prompts[].name] | index("diagnose_battery_drain") != null) and ([.result.prompts[].name] | index("safe_bios_update_plan") != null)' >/dev/null

"$bin" daemon unit > "$tmp_root/prana-daemon.service"
grep -q 'UMask=0077' "$tmp_root/prana-daemon.service"
grep -q 'KillSignal=SIGTERM' "$tmp_root/prana-daemon.service"
grep -q 'NoNewPrivileges=yes' "$tmp_root/prana-daemon.service"
grep -q 'PrivateTmp=yes' "$tmp_root/prana-daemon.service"

"$bin" trace record "$tmp_root/smoke.prana-trace" --json --sysroot "$tmp_root" > "$tmp_root/trace-record.json"
test -s "$tmp_root/smoke.prana-trace"
jq -e '.schema_version == 2 and .ok == true and (.event_count > 0) and (.bytes_written > 0)' "$tmp_root/trace-record.json" >/dev/null

HOME=/root "$bin" trace replay "$tmp_root/smoke.prana-trace" --json --sysroot "$tmp_root" > "$tmp_root/trace-replay.json"
jq -e '.schema_version == 2 and .dmi.status == "missing" and .esrt.status == "missing"' "$tmp_root/trace-replay.json" >/dev/null

"$bin" trace inspect "$tmp_root/smoke.prana-trace" --json > "$tmp_root/trace-inspect.json"
jq -e '.schema_version == 2 and .ok == true and .format_version == 2 and (.event_count > 0)' "$tmp_root/trace-inspect.json" >/dev/null

"$bin" trace audit "$tmp_root/smoke.prana-trace" --json > "$tmp_root/trace-audit.json"
jq -e '.schema_version == 2 and .ok == true and .serial_hits == 0 and .uuid_hits == 0 and .mac_hits == 0 and .username_hits == 0 and .secret_hits == 0' "$tmp_root/trace-audit.json" >/dev/null

"$bin" trace profile-draft "$tmp_root/smoke.prana-trace" --json > "$tmp_root/trace-profile.json"
jq -e '.schema_version == 2 and .ok == true' "$tmp_root/trace-profile.json" >/dev/null

"$bin" diff "$tmp_root/smoke.prana-trace" "$tmp_root/smoke.prana-trace" --json > "$tmp_root/trace-diff.json"
jq -e '.schema_version == 2 and .ok == true and .kernel_changed == false' "$tmp_root/trace-diff.json" >/dev/null

"$bin" history --ledger "$tmp_root/empty-ledger.jsonl" --json > "$tmp_root/history.json"
jq -e '.schema_version == 2 and .ok == true and .record_count == 0' "$tmp_root/history.json" >/dev/null

"$bin" timeline record --dir "$tmp_root/timeline" --sysroot "$tmp_root" --json > "$tmp_root/timeline-record.json"
jq -e '.schema_version == 2 and .ok == true and (.bytes_written > 0)' "$tmp_root/timeline-record.json" >/dev/null

"$bin" timeline list --dir "$tmp_root/timeline" --json > "$tmp_root/timeline-list.json"
jq -e '.schema_version == 2 and .ok == true and .entry_count == 1' "$tmp_root/timeline-list.json" >/dev/null

"$bin" display status --json --sysroot "$tmp_root" > "$tmp_root/display-status.json"
jq -e '.schema_version == 2 and .ok == true and (.compositor | type == "string") and (.backlights | type == "array")' "$tmp_root/display-status.json" >/dev/null

"$bin" setup --json --sysroot "$tmp_root" > "$tmp_root/setup.json"
jq -e '.schema_version == 2 and .ok == true and .apply == false and (.components | length == 8)' "$tmp_root/setup.json" >/dev/null

"$bin" fix --json --sysroot "$tmp_root" > "$tmp_root/fix.json"
jq -e '.schema_version == 2 and .ok == true and .apply_safe == false' "$tmp_root/fix.json" >/dev/null

"$bin" audio list --json --sysroot "$tmp_root" > "$tmp_root/audio-list.json"
jq -e '([.presets[].name] | index("off") != null)' "$tmp_root/audio-list.json" >/dev/null

"$bin" profile list --json > "$tmp_root/profile-list.json"
jq -e '.schema_version == 2 and .scene_count >= 4 and ([.scenes[].spec.name] | index("travel") != null)' "$tmp_root/profile-list.json" >/dev/null

"$bin" watch --plain --count 1 --sysroot "$tmp_root" > "$tmp_root/watch-plain.txt"
grep -q "prana watch" "$tmp_root/watch-plain.txt"

"$bin" daemon --socket "$tmp_root/prana.sock" --interval-ms 50 --max-ticks 1 --sysroot "$tmp_root"

if [[ -n "$dist_dir" ]]; then
  test -x "$dist_dir/prana" || { echo "Missing staged binary in dist dir: $dist_dir/prana" >&2; exit 1; }
  HOME="$tmp_root/home" "$dist_dir/prana" setup --components skill --json --sysroot "$tmp_root" > "$tmp_root/dist-setup.json"
  jq -e '.components[0].id == "skill" and (.components[0].detail | contains("would symlink"))' "$tmp_root/dist-setup.json" >/dev/null
fi

echo "smoke-test passed (${bin}, version=${pkg_ver})"
