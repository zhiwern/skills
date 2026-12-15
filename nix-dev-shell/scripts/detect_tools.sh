#!/usr/bin/env bash
# Crawl a project for dev-tool version requirements.
# Usage: detect_tools.sh [project-root]   (default ".")
# Output: a raw  TOOL<TAB>VERSION<TAB>SOURCE  table, then a deduped
#         "SUGGESTED NIX PACKAGES" list of nixpkgs attribute names.
# Written for bash 3.2 (macOS default) — no associative arrays, no grep -P.
set -u

ROOT="${1:-.}"
cd "$ROOT" 2>/dev/null || { echo "ERROR: cannot cd to $ROOT" >&2; exit 1; }

RAW="$(mktemp 2>/dev/null || echo /tmp/ndss_raw.$$)"
trap 'rm -f "$RAW"' EXIT

emit() {  # tool version source
  [ -n "${2:-}" ] || return 0
  printf '%s\t%s\t%s\n' "$1" "$2" "$3" >>"$RAW"
}

# first version-ish token from an argument (never reads stdin — that would eat
# a surrounding `while read` loop's pipe).
num()  { printf '%s' "${1:-}" | grep -Eo '[0-9]+(\.[0-9]+)*' | head -1; }
maj()  { printf '%s' "$(num "${1:-}")" | cut -d. -f1; }
min()  { printf '%s' "$(num "${1:-}")" | grep -Eo '^[0-9]+\.[0-9]+' | cut -d. -f2; }

# ---------- Java ----------
[ -f .java-version ] && emit java "$(num "$(cat .java-version)")" ".java-version"
if [ -f pom.xml ]; then
  v=$(num "$(grep -Eo '<(maven\.compiler\.release|maven\.compiler\.source|maven\.compiler\.target|java\.version)>[^<]+' pom.xml)")
  emit java "$v" "pom.xml"
fi
for g in build.gradle build.gradle.kts; do
  [ -f "$g" ] || continue
  v=$(grep -Eo 'JavaLanguageVersion\.of\([0-9]+\)|(source|target)Compatibility[^0-9]*[0-9]+|languageVersion[^0-9]*[0-9]+' "$g" | grep -Eo '[0-9]+' | head -1)
  emit java "$v" "$g"
done

# ---------- Python ----------
[ -f .python-version ] && emit python "$(num "$(cat .python-version)")" ".python-version"
if [ -f pyproject.toml ]; then
  v=$(num "$(grep -Eo 'requires-python[^0-9]*[0-9]+\.[0-9]+' pyproject.toml)")
  [ -z "$v" ] && v=$(num "$(grep -Eo 'python[[:space:]]*=[[:space:]]*"[^"]*[0-9]+\.[0-9]+' pyproject.toml)")
  emit python "$v" "pyproject.toml"
fi
[ -f runtime.txt ] && emit python "$(num "$(cat runtime.txt)")" "runtime.txt"

# ---------- Node ----------
[ -f .nvmrc ] && emit node "$(num "$(cat .nvmrc)")" ".nvmrc"
if [ -f package.json ]; then
  v=$(num "$(grep -Eo '"node"[[:space:]]*:[[:space:]]*"[^"]+' package.json)")
  emit node "$v" "package.json"
fi

# ---------- Go ----------
[ -f go.mod ] && emit go "$(num "$(grep -Eo '^go[[:space:]]+[0-9]+\.[0-9]+' go.mod)")" "go.mod"

# ---------- Rust ----------
if [ -f rust-toolchain.toml ]; then
  v=$(grep -Eo 'channel[^"]*"[^"]+' rust-toolchain.toml | grep -Eo '[0-9]+\.[0-9]+(\.[0-9]+)?|stable|beta|nightly' | head -1)
  emit rust "${v:-stable}" "rust-toolchain.toml"
elif [ -f rust-toolchain ]; then
  emit rust "$(head -1 rust-toolchain | tr -d '[:space:]')" "rust-toolchain"
fi

# ---------- Ruby ----------
[ -f .ruby-version ] && emit ruby "$(num "$(cat .ruby-version)")" ".ruby-version"

# ---------- asdf / mise (.tool-versions) ----------
if [ -f .tool-versions ]; then
  while IFS=' ' read -r tool ver _; do
    case "${tool:-}" in ''|\#*) continue;; esac
    emit "$tool" "$ver" ".tool-versions"
  done < .tool-versions
fi

# ---------- map one tool+version -> nixpkgs attr ----------
nix_attr() {
  tool="$1"; ver="$(num "$2")"; M="$(maj "$ver")"; m="$(min "$ver")"
  case "$tool" in
    java|jdk|temurin|adoptopenjdk|openjdk|zulu|corretto)
      if [ "$M" = "1" ] && [ -n "$m" ]; then printf 'jdk%s' "$m"; else printf 'jdk%s' "$M"; fi ;;
    python) printf 'python%s%s' "$M" "$m" ;;
    node|nodejs) printf 'nodejs_%s' "$M" ;;
    go|golang) if [ -n "$m" ]; then printf 'go_%s_%s' "$M" "$m"; else printf 'go'; fi ;;
    ruby) if [ -n "$m" ]; then printf 'ruby_%s_%s' "$M" "$m"; else printf 'ruby'; fi ;;
    rust|rustc|cargo) printf 'rustc cargo' ;;
    maven) printf 'maven' ;;
    gradle) printf 'gradle' ;;
    pnpm) printf 'pnpm' ;;
    yarn) printf 'yarn' ;;
    *) printf '%s' "$tool" ;;
  esac
}

# ---------- build-tool presence (no version) ----------
[ -f gradlew ] && emit gradle "present" "gradlew"
{ [ -f mvnw ] || [ -f pom.xml ]; } && emit maven "present" "maven wrapper/pom"
[ -f pnpm-lock.yaml ] && emit pnpm "present" "pnpm-lock.yaml"
[ -f yarn.lock ] && emit yarn "present" "yarn.lock"

# ---------- report ----------
echo "=== DETECTED ==="
if [ -s "$RAW" ]; then
  printf 'TOOL\tVERSION\tSOURCE\n'
  sort -u "$RAW"
else
  echo "(nothing detected — ask the user which tools the project needs)"
fi

echo
echo "=== SUGGESTED NIX PACKAGES ==="
if [ -s "$RAW" ]; then
  sort -u "$RAW" | while IFS="$(printf '\t')" read -r tool ver src; do
    nix_attr "$tool" "$ver"; printf '\n'
  done | sort -u | grep -v '^$'
else
  echo "(none)"
fi
