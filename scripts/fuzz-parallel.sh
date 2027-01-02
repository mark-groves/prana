#!/usr/bin/env bash
set -euo pipefail

# Run Blood VM property fuzz tests in parallel across CPU cores on one runner:
# - Warms the workspace store once via `blood check`
# - Runs each @tag("fuzz-heavy") test in its own `--read-only-store` process
# - Runs `--skip-tag fuzz-heavy` in parallel so all remaining + newly added taped
#   property tests are automatically covered
# - Asserts exact partition completeness (zero silently skipped targets)

seeds="${1:-100}"
if ! [[ "$seeds" =~ ^[1-9][0-9]*$ ]]; then
  echo "Usage: $0 [positive-integer-seeds]" >&2
  exit 2
fi

blood check

tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT

list_json="$tmp_dir/heavy-list.json"
blood --read-only-store --json test --list --tag fuzz-heavy > "$list_json"
heavy_expected="$(jq -r '.listed' "$list_json")"
if ! [[ "$heavy_expected" =~ ^[1-9][0-9]*$ ]]; then
  echo "Expected >=1 @tag(\"fuzz-heavy\") test, got: ${heavy_expected}" >&2
  exit 1
fi

mapfile -t heavy_names < <(jq -r '.choices[].name' "$list_json")
if [[ "${#heavy_names[@]}" -ne "$heavy_expected" ]]; then
  echo "Tag list count mismatch: listed=${heavy_expected} names=${#heavy_names[@]}" >&2
  exit 1
fi

pids=()
labels=()
out_files=()
err_files=()

# Launch the catch-all worker for all non-heavy tests first so it overlaps with heavy workers.
rest_out="$tmp_dir/worker-rest.json"
rest_err="$tmp_dir/worker-rest.err"
blood --read-only-store --json test --fuzz "$seeds" --skip-tag fuzz-heavy > "$rest_out" 2> "$rest_err" &
pids+=("$!")
labels+=("skip-tag:fuzz-heavy")
out_files+=("$rest_out")
err_files+=("$rest_err")

idx=0
for name in "${heavy_names[@]}"; do
  idx=$((idx + 1))
  w_out="$tmp_dir/worker-heavy-${idx}.json"
  w_err="$tmp_dir/worker-heavy-${idx}.err"
  blood --read-only-store --json test --fuzz "$seeds" --exact -k "$name" > "$w_out" 2> "$w_err" &
  pids+=("$!")
  labels+=("$name")
  out_files+=("$w_out")
  err_files+=("$w_err")
done

failed=0
heavy_executed_total=0
rest_executed=0

for i in "${!pids[@]}"; do
  rc=0
  wait "${pids[$i]}" || rc=$?
  label="${labels[$i]}"
  w_out="${out_files[$i]}"
  w_err="${err_files[$i]}"

  if [[ "$rc" -ne 0 ]]; then
    echo "::error::Fuzz worker failed (rc=${rc}): ${label}" >&2
    if [[ -s "$w_err" ]]; then
      cat "$w_err" >&2
    fi
    if [[ -s "$w_out" ]]; then
      jq 'del(.choices, .exclusions) + {failed_choices: [.choices[]? | select((.observation?.stop? != null and .observation.stop != "Complete") or (.refusal? != null and .refusal != ""))]}' "$w_out" >&2 || cat "$w_out" >&2
    fi
    failed=1
    continue
  fi

  summary="$(jq -r '"ok=\(.ok) executed=\(.executed) passed=\(.passed) failed=\(.failed) skipped=\(.skipped)"' "$w_out")"
  ok_val="$(jq -r '.ok' "$w_out")"
  exec_val="$(jq -r '.executed' "$w_out")"
  fail_val="$(jq -r '.failed' "$w_out")"
  echo "[fuzz --fuzz ${seeds}] ${label}: ${summary}"

  if [[ "$ok_val" != "true" || "$fail_val" != "0" ]]; then
    echo "::error::Fuzz worker reported failure: ${label} (${summary})" >&2
    jq 'del(.choices, .exclusions) + {failed_choices: [.choices[]? | select((.observation?.stop? != null and .observation.stop != "Complete") or (.refusal? != null and .refusal != ""))]}' "$w_out" >&2 || cat "$w_out" >&2
    failed=1
    continue
  fi

  if [[ "$i" -eq 0 ]]; then
    rest_executed="$exec_val"
  else
    if [[ "$exec_val" -ne 1 ]]; then
      echo "::error::Heavy fuzz worker expected executed=1, got ${exec_val}: ${label}" >&2
      failed=1
    fi
    heavy_executed_total=$((heavy_executed_total + exec_val))
  fi
done

if [[ "$failed" -ne 0 ]]; then
  exit 1
fi

if [[ "$heavy_executed_total" -ne "$heavy_expected" ]]; then
  echo "::error::Heavy fuzz count mismatch: executed=${heavy_executed_total} expected=${heavy_expected}" >&2
  exit 1
fi

if [[ "$rest_executed" -lt 1 ]]; then
  echo "::error::Expected >=1 non-heavy fuzz test via --skip-tag fuzz-heavy, executed=${rest_executed}" >&2
  exit 1
fi

echo "Parallel fuzz complete: seeds=${seeds} heavy=${heavy_executed_total}/${heavy_expected} other=${rest_executed} total=$((heavy_executed_total + rest_executed))"
