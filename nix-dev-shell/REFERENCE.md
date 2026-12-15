# Nix Dev Shell — Reference

## flake.nix template

Substitute the confirmed tool list into `tools` and the FHS-only libs into `fhsLibs`. Everything else is fixed.

```nix
{
  description = "Cross-platform dev shell for <project>";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin" ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f system);
    in {
      devShells = forAllSystems (system:
        let
          pkgs = import nixpkgs { inherit system; };

          # Tools confirmed with the user (pinned by nixpkgs attr name).
          tools = with pkgs; [
            jdk21
            python312
            nodejs_20
          ];

          # Extra shared libs only the Linux FHS sandbox needs at runtime.
          fhsLibs = with pkgs; [
            zlib
            stdenv.cc.cc.lib
          ];

          shellHook = ''
            echo "── dev shell ──"
            command -v java    >/dev/null && echo "java:   $(java -version 2>&1 | head -1)"
            command -v python3 >/dev/null && echo "python: $(python3 --version)"
            command -v node    >/dev/null && echo "node:   $(node --version)"
          '';
        in {
          default =
            if pkgs.stdenv.isLinux then
              # FHS-compliant sandbox (Linux only). `.env` makes it a `nix develop` shell.
              (pkgs.buildFHSEnv {
                name = "<project>-fhs";
                targetPkgs = p: tools ++ fhsLibs ++ (with p; [
                  bashInteractive coreutils gcc glibc
                ]);
                profile = shellHook;
                runScript = "bash";
              }).env
            else
              # macOS: no FHS, plain dev shell with the same tools.
              pkgs.mkShell {
                packages = tools;
                inherit shellHook;
              };
        });
    };
}
```

### Why it is shaped this way

- **`forAllSystems` over flake-utils** — no extra flake input; `nixpkgs.lib.genAttrs` is enough.
- **`buildFHSEnv` is Linux-only** — it relies on Linux user namespaces / bubblewrap. Calling it on Darwin fails to evaluate, so the `stdenv.isLinux` branch is mandatory.
- **`.env` attribute** — `buildFHSEnv` builds a runnable wrapper; its `.env` attr is the form `nix develop` / `nix-shell` consume. `runScript` is only used by `nix run`.
- **`profile` vs `shellHook`** — FHS uses `profile`; `mkShell` uses `shellHook`. The same string is fed to both so the two platforms behave alike.
- **`targetPkgs` base set** — `bashInteractive coreutils gcc glibc` give a usable FHS userland; add more via the user's FHS-libs answer.

## Manifest → nixpkgs attr mapping

`detect_tools.sh` already emits suggested attrs; this is the rule it applies and what to fall back on manually.

| Tool | Source files | Version seen | nixpkgs attr |
|------|--------------|--------------|--------------|
| Java | `.java-version`, `pom.xml` (`maven.compiler.release`/`java.version`), `build.gradle[.kts]` (`JavaLanguageVersion.of`, `sourceCompatibility`), `.tool-versions` | `21` / `17` / `1.8` | `jdk21`, `jdk17`, `jdk8` |
| Python | `.python-version`, `pyproject.toml` (`requires-python`), `runtime.txt`, `.tool-versions` | `3.12` | `python312` |
| Node | `.nvmrc`, `package.json` (`engines.node`), `.tool-versions` | `20` | `nodejs_20` |
| Go | `go.mod` (`go 1.22`), `.tool-versions` | `1.22` | `go_1_22` (else `go`) |
| Rust | `rust-toolchain.toml`, `rust-toolchain`, `.tool-versions` | `stable` / `1.78` | `rustc cargo` (for exact pins use the `rust-overlay` / `fenix` flake input) |
| Ruby | `.ruby-version`, `.tool-versions` | `3.2` | `ruby_3_2` (else `ruby`) |

Notes:
- Old-style Java `1.8` → `jdk8` (the `1.` prefix is dropped).
- If an attr does not exist in nixpkgs (e.g. a very new/old point release), fall back to the nearest available major (`python311`, `jdk17`) and tell the user.
- Build tools detected by lockfile/wrapper presence: `gradlew`→`gradle`, `mvnw`/`pom.xml`→`maven`, `pnpm-lock.yaml`→`pnpm`, `yarn.lock`→`yarn`.

## Troubleshooting

- **`error: experimental Nix feature 'nix-command' is disabled`** — flakes not enabled; `preflight.sh` should have caught this and offered `enable_flakes.sh`. If a system `/etc/nix/nix.conf` overrides the user conf, run (with sudo): `echo 'experimental-features = nix-command flakes' | sudo tee -a /etc/nix/nix.conf` then restart `nix-daemon` on Linux multi-user.
- **`flake.nix` changes ignored** — flakes only see git-tracked files. `git add flake.nix`.
- **`buildFHSEnv` on macOS fails** — expected; the flake must branch on `stdenv.isLinux`. If you see this, the template was edited incorrectly.
- **Binary still can't find a `.so` inside the FHS shell** — add the providing package to `fhsLibs` (e.g. `libGL`, `glib`, `icu`, `openssl`).
- **Slow first `nix develop`** — first entry downloads/builds the closure; subsequent entries hit the store cache.
