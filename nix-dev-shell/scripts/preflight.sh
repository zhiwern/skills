#!/usr/bin/env bash
# Preflight for nix-dev-shell. Verifies nix is installed and flakes are enabled.
# Exit codes: 0 = OK, 1 = nix missing, 2 = flakes disabled.
set -u

if ! command -v nix >/dev/null 2>&1; then
  cat <<'EOF'
ABORT: nix is not installed.
Install it, then re-run:
  Determinate installer (recommended): https://github.com/DeterminateSystems/nix-installer
  Official:                            https://nixos.org/download
EOF
  exit 1
fi
echo "OK: $(nix --version 2>/dev/null)"

# Read the effective experimental-features (works across nix versions).
feat=$(nix config show 2>/dev/null | grep -i '^experimental-features' || true)
[ -z "$feat" ] && feat=$(nix show-config 2>/dev/null | grep -i '^experimental-features' || true)

if printf '%s' "$feat" | grep -q 'nix-command' && printf '%s' "$feat" | grep -q 'flakes'; then
  echo "OK: flakes enabled"
  exit 0
fi

# Fallback: probe the flake subcommand directly.
if nix flake --help >/dev/null 2>&1; then
  echo "OK: flakes enabled (probe)"
  exit 0
fi

cat <<'EOF'
NEEDS-ENABLE: nix-command + flakes are not enabled.
They can be turned on for your user by adding to ~/.config/nix/nix.conf:
  experimental-features = nix-command flakes
The skill will ask your permission before doing this (scripts/enable_flakes.sh).
EOF
exit 2
