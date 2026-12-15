# skills

Yet another repo of my personal AI tools — a curated collection of [Agent Skills](https://docs.claude.com/en/docs/claude-code/skills) for Claude Code and compatible agent runtimes.

Each top-level directory is a self-contained skill built around a `SKILL.md` file with YAML frontmatter (`name`, `description`) plus any supporting references, scripts, or templates the skill needs.

## Skills

| Skill | What it does | Invoke |
| --- | --- | --- |
| [commit-for-me](./commit-for-me/) | Drafts a Conventional Commits message from the real diff, gets approval, commits, then optionally updates `CHANGELOG.md` before pushing. Never commits without approval. | `/commit-for-me` |
| [caveman](./caveman/) | Ultra-compressed communication mode that cuts output tokens while keeping technical accuracy. Levels: `lite`, `full`, `ultra`, and the `wenyan-*` classical variants. | `/caveman` |
| [nix-dev-shell](./nix-dev-shell/) | Generates a cross-platform `flake.nix` with an FHS-compliant dev shell (Linux) that degrades cleanly to `mkShell` on macOS, detecting tool versions from the repo. | `/nix-dev-shell` |
| [tdd](./tdd/) | Test-driven development reference for the red → green loop: what a good test is, where tests live, anti-patterns, and the rules that keep the loop honest. | `/tdd` |
| [write-a-skill](./write-a-skill/) | Scaffolds new agent skills with the right structure, progressive disclosure, and bundled resources. | `/write-a-skill` |
| [ponytail](./ponytail/) | Forces the laziest solution that actually works — YAGNI, stdlib over custom code, one line before fifty. Levels: `lite`, `full`, `ultra`. | `/ponytail` |

## Layout

```
skills/
├── <skill-name>/
│   ├── SKILL.md        # frontmatter + instructions (required)
│   ├── REFERENCE.md    # deeper reference material (optional)
│   ├── scripts/        # helper scripts the skill runs (optional)
│   └── ...             # any other bundled resources
└── README.md
```

The `SKILL.md` frontmatter drives discovery:

```yaml
---
name: skill-name
description: One or two sentences on when the agent should load this skill.
---
```

## Install

Skills are loaded from a `skills/` directory that the agent runtime scans. For Claude Code, symlink or copy a skill into `~/.claude/skills/`:

```bash
git clone https://github.com/zhiwern/skills.git
ln -s "$(pwd)/skills/<skill-name>" ~/.claude/skills/<skill-name>
```

Or copy the whole set:

```bash
cp -R skills/* ~/.claude/skills/
```

Restart or start a new agent session to pick up newly added skills. Skills with `Manual invoke only` in their description are meant to be triggered explicitly (e.g. `/commit-for-me`), while others can be loaded automatically by the agent when the task matches their description.

## Adding a skill

Use the [write-a-skill](./write-a-skill/) skill to scaffold a new one, drop the directory at the repo root, then add a row to the table above.

## License

Individual skills may carry their own license (see each `SKILL.md`); otherwise this repo is provided as-is for personal use.
