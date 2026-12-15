---
name: nix-dev-shell
description: Generate a cross-platform Nix flake.nix providing an FHS-compliant dev shell, detecting required tool versions from the repo. Manual invoke only via /nix-dev-shell.
---

# Nix Dev Shell

Generate a cross-platform `flake.nix` at the project root that gives a reproducible dev shell. On **Linux** the shell is FHS-compliant via `buildFHSEnv`; on **macOS** it degrades to a plain `mkShell` (macOS is not FHS and `buildFHSEnv` is Linux-only). The user enters it with `nix develop`.

**This skill writes one file: `flake.nix`.** It does not enter the shell unless asked.

## Process

### 1. Preflight — verify nix, offer to enable flakes

Run the bundled check:

```bash
bash skills/nix-dev-shell/scripts/preflight.sh
```

- Exit **1** → nix not installed. **Stop.** Relay the install link; do not generate anything (the skill cannot install nix for the user).
- Exit **2** → `nix-command` + `flakes` not enabled. **Do not edit nix config silently.** Ask permission first with **AskUserQuestion**: "nix-command + flakes are off. Enable them for your user by writing `experimental-features = nix-command flakes` to `~/.config/nix/nix.conf`?" Options: **Enable now** / **Show me the command, I'll run it** / **Abort**.
  - *Enable now* → run `bash skills/nix-dev-shell/scripts/enable_flakes.sh` (no sudo; merges + backs up the conf), then **re-run preflight** to confirm exit 0. If it returns exit 2 again, a system `/etc/nix/nix.conf` overrides it — relay the printed `sudo` command for the user to run themselves.
  - *Show me the command* → print the `enable_flakes.sh` invocation (or the one-line conf edit) and stop until they confirm it's done.
  - *Abort* → stop.
- Exit **0** → continue.

### 2. Crawl the project for required tool versions

```bash
bash skills/nix-dev-shell/scripts/detect_tools.sh .
```

The script scans manifests (`pom.xml`, `build.gradle`, `.java-version`, `pyproject.toml`, `.python-version`, `.nvmrc`, `package.json`, `go.mod`, `rust-toolchain*`, `.ruby-version`, `.tool-versions`) and prints a raw `TOOL  VERSION  SOURCE` table plus a **SUGGESTED NIX PACKAGES** list of nixpkgs attrs.

If detection is thin, supplement with tree-sitter (`index_codebase` → `search_symbol`) to spot runtime hints — but never read whole files to find versions. See the manifest→attr mapping in [REFERENCE.md](REFERENCE.md).

### 3. Confirm the toolset with the user

Use **AskUserQuestion** — one round. Present the detected versions and let the user adjust:

- **Tools & versions** — confirm each detected `tool@version` (mapped to its nixpkgs attr, e.g. `jdk21`, `python312`, `nodejs_20`). Versions are pinned by **nixpkgs attribute name**, not exact semver.
- **Extra packages** — common build deps not in a manifest (e.g. `maven`, `gradle`, `pnpm`, `pkg-config`, `gcc`, `openssl`).
- **FHS libs (Linux)** — any shared libraries the project's binaries dlopen at runtime (e.g. `zlib`, `libGL`, `stdenv.cc.cc.lib`). Defaults cover the common case.

Skip a question if there is genuinely nothing to decide.

### 4. Write flake.nix

If `flake.nix` already exists at the root, show the user the diff and confirm before overwriting.

Generate from the template in [REFERENCE.md](REFERENCE.md):
- `inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable"`
- `systems = [ "x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin" ]`
- `devShells.default` branches on `pkgs.stdenv.isLinux`: `buildFHSEnv {...}).env` on Linux, `mkShell {...}` on macOS, **sharing the same tool list and shellHook**.
- `shellHook` prints the active tool versions so the user sees the env is live.

Write the file to the **project root**, not the skill dir.

### 5. Hand off

Tell the user to run `nix develop` from the project root. Note the first entry compiles/downloads and is slow; later entries are cached. Offer to run `nix develop --command true` to validate the flake evaluates. Mention `git add flake.nix` — flakes ignore untracked files in a git repo.
