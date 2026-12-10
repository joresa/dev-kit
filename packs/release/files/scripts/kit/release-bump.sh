#!/usr/bin/env bash
# dev-kit release pack — set one version in every manifest the project has.
#
#   scripts/kit/release-bump.sh [--dry-run] X.Y.Z    update manifests (or only show what would change)
#   scripts/kit/release-bump.sh --check X.Y.Z        exit 1 unless every manifest already holds X.Y.Z
#
# Manifests (whichever exist; node_modules, target, .git, vendor and virtualenvs are skipped):
#   package.json   — root (incl. npm workspaces, keeps package-lock.json in step) and any other
#                    package.json that carries a "version" field; via `npm version --no-git-tag-version`
#   pyproject.toml — `version = "…"` under [project] or [tool.poetry] (a dynamic version is left alone)
#   Cargo.toml     — `version = "…"` under [package] or [workspace.package]
#   VERSION        — the file at the repository root
# A leading "v" is accepted (v1.2.3 == 1.2.3). Never commits, tags or pushes.
set -euo pipefail

# Arrays and string operations below need bash 4; macOS ships 3.2, where they fail with a syntax error.
if ((BASH_VERSINFO[0] < 4)); then
  echo "❌ $(basename "$0") needs bash 4+ (macOS ships 3.2): brew install bash" >&2; exit 1
fi

usage() { sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'; exit "${1:-0}"; }

mode=apply
version=""
while (($#)); do
  case "$1" in
    --dry-run|-n) mode=dry-run; shift ;;
    --check) mode=check; shift ;;
    -h|--help) usage 0 ;;
    -*) echo "❌ unknown option $1" >&2; usage 1 ;;
    *) [[ -z "$version" ]] || { echo "❌ only one version may be given" >&2; exit 1; }
       version="$1"; shift ;;
  esac
done
[[ -n "$version" ]] || { echo "❌ missing version" >&2; usage 1; }
version="${version#v}"

semver_re='^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(-(0|[1-9][0-9]*|[0-9]*[A-Za-z-][0-9A-Za-z-]*)(\.(0|[1-9][0-9]*|[0-9]*[A-Za-z-][0-9A-Za-z-]*))*)?(\+[0-9A-Za-z-]+(\.[0-9A-Za-z-]+)*)?$'
if [[ ! "$version" =~ $semver_re ]]; then
  echo "❌ '$version' is not a valid semantic version (expected X.Y.Z, X.Y.Z-rc.N, …)" >&2
  exit 1
fi

root="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$root"

changed=0 mismatched=0 found=0

# find_manifests <name> — manifest paths relative to the root, excluding dependency/build dirs.
find_manifests() {
  find . -maxdepth 4 \( -name node_modules -o -name .git -o -name target -o -name vendor -o -name dist \
            -o -name build -o -name .venv -o -name venv -o -name .tox \) -prune -o \
         -type f -name "$1" -print | sed 's|^\./||' | sort
}

# report <file> <old> — shared bookkeeping for every manifest type.
report() {
  local file="$1" old="$2"
  found=$((found + 1))
  if [[ "$old" == "$version" ]]; then
    printf '  = %-40s %s\n' "$file" "$old"
    return 1
  fi
  case "$mode" in
    check)   printf '  ✗ %-40s %s (expected %s)\n' "$file" "${old:-<none>}" "$version"; mismatched=$((mismatched + 1)); return 1 ;;
    dry-run) printf '  ~ %-40s %s → %s (dry run)\n' "$file" "${old:-<none>}" "$version"; return 1 ;;
  esac
  printf '  ~ %-40s %s → %s\n' "$file" "${old:-<none>}" "$version"
  changed=$((changed + 1))
  return 0
}

json_version() { # json_version <package.json> — prints "version" or nothing
  node -e 'try { const v = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8")).version; if (v !== undefined) process.stdout.write(String(v)); } catch (e) { process.exit(2); }' "$1"
}

# toml_version <file> <section regex> — prints the first `version = "…"` inside a matching section.
toml_version() {
  awk -v sect="$2" '
    /^[[:space:]]*\[/ { in_s = ($0 ~ sect) }
    in_s && /^[[:space:]]*version[[:space:]]*=[[:space:]]*"/ {
      v = $0; sub(/^[^"]*"/, "", v); sub(/".*$/, "", v); print v; exit
    }' "$1"
}

# toml_set <file> <section regex> — rewrites that line in place, keeping its formatting.
toml_set() {
  local tmp; tmp="$(mktemp)"
  awk -v sect="$2" -v ver="$version" '
    /^[[:space:]]*\[/ { in_s = ($0 ~ sect) }
    in_s && !done && /^[[:space:]]*version[[:space:]]*=[[:space:]]*"/ {
      sub(/"[^"]*"/, "\"" ver "\""); done = 1
    }
    { print }' "$1" > "$tmp"
  cat "$tmp" > "$1"
  rm -f "$tmp"
}

echo "Target version: $version  (mode: $mode)"

# ---- package.json ---------------------------------------------------------
mapfile -t pkgs < <(find_manifests package.json)
if ((${#pkgs[@]})); then
  declare -A before=()
  for f in "${pkgs[@]}"; do
    before[$f]="$(json_version "$f")" || { echo "  ⚠️  $f is not valid JSON — skipped"; before[$f]="<invalid>"; }
  done
  if [[ "$mode" == apply ]]; then
    command -v npm >/dev/null 2>&1 || { echo "❌ package.json found but npm is not installed" >&2; exit 1; }
    # Root with workspaces first, so npm keeps package-lock.json in step for all of them at once.
    if [[ -f package.json && "${before[package.json]}" != "<invalid>" ]] \
       && node -e 'process.exit(JSON.parse(require("fs").readFileSync("package.json","utf8")).workspaces ? 0 : 1)'; then
      # --no-workspaces-update: never create node_modules or a lockfile as a side effect.
      npm version "$version" --no-git-tag-version --allow-same-version \
        --workspaces --include-workspace-root --no-workspaces-update >/dev/null 2>&1 \
        || echo "  ⚠️  npm workspaces bump reported an error — continuing one manifest at a time"
    fi
  fi
  for f in "${pkgs[@]}"; do
    old="${before[$f]}"
    [[ "$old" == "<invalid>" ]] && continue
    [[ -n "$old" || "$f" == package.json ]] || continue # nested manifests without a version are not versioned
    report "$f" "$old" || continue
    if [[ "$(json_version "$f")" != "$version" ]]; then
      (cd "$(dirname "$f")" && npm version "$version" --no-git-tag-version --allow-same-version >/dev/null)
    fi
  done
  if [[ "$mode" == apply && $changed -gt 0 && -f package-lock.json ]]; then
    if npm install --package-lock-only --ignore-scripts --no-audit --no-fund >/dev/null 2>&1; then
      echo "  ~ package-lock.json                        refreshed (workspace versions)"
    else
      echo "  ⚠️  could not refresh package-lock.json — run 'npm install --package-lock-only' and commit it"
    fi
  fi
fi

# ---- pyproject.toml -------------------------------------------------------
mapfile -t pys < <(find_manifests pyproject.toml)
for f in ${pys[@]+"${pys[@]}"}; do
  sect='^[[:space:]]*\[(project|tool\.poetry)\][[:space:]]*$'
  old="$(toml_version "$f" "$sect")"
  if [[ -z "$old" ]]; then
    echo "  - $f has no static version (dynamic or absent) — skipped"; continue
  fi
  report "$f" "$old" && toml_set "$f" "$sect"
done

# ---- Cargo.toml -----------------------------------------------------------
mapfile -t crates < <(find_manifests Cargo.toml)
for f in ${crates[@]+"${crates[@]}"}; do
  sect='^[[:space:]]*\[(package|workspace\.package)\][[:space:]]*$'
  old="$(toml_version "$f" "$sect")"
  [[ -n "$old" ]] || continue # `version.workspace = true` members inherit the workspace version
  report "$f" "$old" && toml_set "$f" "$sect"
done
if ((${#crates[@]})) && [[ "$mode" == apply && $changed -gt 0 && -f Cargo.lock ]]; then
  echo "  ℹ️  Cargo.lock: refresh it with 'cargo update --workspace' (or any cargo build) and commit it"
fi

# ---- VERSION --------------------------------------------------------------
if [[ -f VERSION ]]; then
  old="$(tr -d '[:space:]' < VERSION)"
  old="${old#v}"
  if report VERSION "$old"; then printf '%s\n' "$version" > VERSION; fi
fi

echo ""
if ((found == 0)); then
  echo "⚠️  No versioned manifest found (package.json, pyproject.toml, Cargo.toml, VERSION)."
  [[ "$mode" == check ]] && exit 1
  exit 0
fi
case "$mode" in
  check)
    if ((mismatched)); then echo "❌ $mismatched manifest(s) do not hold $version"; exit 1; fi
    echo "✅ All $found manifest(s) hold $version" ;;
  dry-run) echo "Dry run — nothing written. Run without --dry-run to apply." ;;
  apply)
    echo "✅ $changed manifest(s) updated to $version ($found checked)."
    echo "   Review with 'git diff', then commit: chore(release): bump version to $version" ;;
esac
