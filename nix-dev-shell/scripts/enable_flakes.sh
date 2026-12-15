#!/usr/bin/env bash
# Enable the nix-command + flakes experimental features for the CURRENT USER.
# Writes to ~/.config/nix/nix.conf (a client-side setting — honored even on
# multi-user/daemon installs, so no sudo is needed in the common case).
# Idempotent: merges into an existing experimental-features line, dedupes,
# and backs up the file first. Run ONLY after the user has granted permission.
set -u

CONF="${NIX_USER_CONF:-$HOME/.config/nix/nix.conf}"
mkdir -p "$(dirname "$CONF")"
[ -f "$CONF" ] || : >"$CONF"

# Collect existing feature tokens (if any), add ours, dedupe.
existing=$(grep -E '^[[:space:]]*experimental-features[[:space:]]*=' "$CONF" 2>/dev/null \
            | tail -1 | sed -E 's/^[^=]*=//')
feats=$(printf '%s nix-command flakes\n' "$existing" | tr ' ' '\n' \
            | grep -v '^$' | sort -u | tr '\n' ' ' | sed -E 's/[[:space:]]+$//')

backup="$CONF.bak.$$"
cp "$CONF" "$backup" 2>/dev/null || true

# Drop any old experimental-features lines, then append the merged one.
tmp="$(mktemp 2>/dev/null || echo "$CONF.tmp.$$")"
grep -vE '^[[:space:]]*experimental-features[[:space:]]*=' "$CONF" >"$tmp" 2>/dev/null || true
printf 'experimental-features = %s\n' "$feats" >>"$tmp"
mv "$tmp" "$CONF"

echo "Wrote: $CONF"
echo "  experimental-features = $feats"
echo "Backup: $backup"

# Verify the client now sees flakes.
feat=$(nix config show 2>/dev/null | grep -i '^experimental-features' || true)
[ -z "$feat" ] && feat=$(nix show-config 2>/dev/null | grep -i '^experimental-features' || true)
if printf '%s' "$feat" | grep -q 'nix-command' && printf '%s' "$feat" | grep -q 'flakes'; then
  echo "OK: flakes + nix-command now enabled"
  exit 0
fi
cat <<EOF
NOTE: $CONF was updated but the active config still does not report flakes.
This usually means a system-level /etc/nix/nix.conf overrides it. Run, with sudo:
  echo 'experimental-features = nix-command flakes' | sudo tee -a /etc/nix/nix.conf
  sudo systemctl restart nix-daemon   # Linux multi-user only
EOF
exit 2
