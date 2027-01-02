#!/usr/bin/env bash
set -euo pipefail

# Fast static preflight checks (no Blood toolchain required):
# - Version consistency across package.blood, src/cli.blood, PKGBUILD, flake.nix, docs/prana.1
# - Optional git tag match (--tag vX.Y.Z)
# - Blood toolchain pin consistency between package.blood and .github/actions/setup-blood/action.yml
# - Shell syntax (bash -n) and shellcheck on hooks/*.sh and scripts/*.sh

expected_tag=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --tag)
      if [[ $# -lt 2 || -z "$2" ]]; then
        echo "Usage: $0 [--tag vX.Y.Z]" >&2
        exit 2
      fi
      expected_tag="$2"
      shift 2
      ;;
    *)
      echo "Usage: $0 [--tag vX.Y.Z]" >&2
      exit 2
      ;;
  esac
done

pkg_ver="$(sed -n 's/^[[:space:]]*version:[[:space:]]*"\([^"]*\)".*/\1/p' package.blood | head -n 1)"
cli_const_ver="$(sed -n 's/^pub const PRANA_VERSION: str = "\([^"]*\)".*/\1/p' src/cli.blood | head -n 1)"
aur_ver="$(sed -n 's/^pkgver=\(.*\)$/\1/p' packaging/aur/PKGBUILD | head -n 1)"
nix_ver="$(sed -n 's/^[[:space:]]*version = "\([^"]*\)";/\1/p' flake.nix | head -n 1)"
man_ver="$(head -n 1 docs/prana.1 | sed -n 's/.*"prana \([^"]*\)".*/\1/p')"

mapfile -t cli_attr_vers < <(sed -n 's/^[[:space:]]*version:[[:space:]]*"\([^"]*\)",.*/\1/p' src/cli.blood)

echo "versions: package.blood=${pkg_ver} PRANA_VERSION=${cli_const_ver} cli_attrs=${#cli_attr_vers[@]} PKGBUILD=${aur_ver} flake.nix=${nix_ver} prana.1=${man_ver}"

test -n "$pkg_ver"
test "$cli_const_ver" = "$pkg_ver" || { echo "src/cli.blood PRANA_VERSION (${cli_const_ver}) != package.blood (${pkg_ver})" >&2; exit 1; }
test "${#cli_attr_vers[@]}" -ge 2 || { echo "Expected >=2 @cli.Command version attributes in src/cli.blood, found ${#cli_attr_vers[@]}" >&2; exit 1; }
for v in "${cli_attr_vers[@]}"; do
  test "$v" = "$pkg_ver" || { echo "src/cli.blood @cli.Command version (${v}) != package.blood (${pkg_ver})" >&2; exit 1; }
done
test "$aur_ver" = "$pkg_ver" || { echo "packaging/aur/PKGBUILD (${aur_ver}) != package.blood (${pkg_ver})" >&2; exit 1; }
test "$nix_ver" = "$pkg_ver" || { echo "flake.nix (${nix_ver}) != package.blood (${pkg_ver})" >&2; exit 1; }
test "$man_ver" = "$pkg_ver" || { echo "docs/prana.1 (${man_ver}) != package.blood (${pkg_ver})" >&2; exit 1; }

if [[ -n "$expected_tag" ]]; then
  want_tag="v${pkg_ver}"
  if [[ "$expected_tag" != "$want_tag" ]]; then
    echo "Tag ${expected_tag} does not match package.blood version ${want_tag}" >&2
    exit 1
  fi
  echo "tag: ${expected_tag} matches package.blood"
fi

pkg_toolchain="$(sed -n 's/^[[:space:]]*toolchain:[[:space:]]*"\([^"]*\)".*/\1/p' package.blood | head -n 1)"
action_toolchain="$(awk '
  /^  blood-version:/ { in_block=1; next }
  in_block && /^  [a-zA-Z0-9_-]+:/ { in_block=0 }
  in_block && /^[[:space:]]*default:/ {
    sub(/^[[:space:]]*default:[[:space:]]*"?/, "")
    sub(/"?[[:space:]]*$/, "")
    print
    exit
  }
' .github/actions/setup-blood/action.yml)"

echo "toolchain: package.blood=${pkg_toolchain} setup-blood=${action_toolchain}"
test -n "$pkg_toolchain"
test "$action_toolchain" = "$pkg_toolchain" || {
  echo "setup-blood default blood-version (${action_toolchain}) != package.blood toolchain (${pkg_toolchain})" >&2
  exit 1
}

shopt -s nullglob
shell_files=(hooks/*.sh scripts/*.sh)
if [[ ${#shell_files[@]} -gt 0 ]]; then
  for f in "${shell_files[@]}"; do
    bash -n "$f"
  done
  if command -v shellcheck >/dev/null 2>&1; then
    shellcheck "${shell_files[@]}"
  else
    echo "warning: shellcheck not installed; skipped static shell lint" >&2
  fi
  echo "shell checks passed (${#shell_files[@]} files)"
fi
