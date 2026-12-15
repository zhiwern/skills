---
name: commit-for-me
description: Draft a Conventional Commits message from the diff, get approval, commit, then optionally update CHANGELOG.md before pushing. Manual invoke only via /commit-for-me.
---

# Commit For Me

Draft a Conventional Commits message from the actual diff, get explicit approval, then commit. NEVER commit before approval.

## Workflow

### 1. Determine scope

```bash
git status --short
git diff --cached --stat
```

- Staged changes exist → commit **staged only**. Diff with `git diff --cached`.
- Nothing staged but working tree dirty → fallback to **all changes**: review `git diff` + untracked files, plan to `git add -A` after approval.
- Tree fully clean → say so and stop.

### 2. Analyze the diff

Read the full diff (`git diff --cached` or `git diff`) plus untracked file contents if small. Also check `git log --oneline -5` to match the repo's existing message style. Determine:

- **type**: `feat` | `fix` | `refactor` | `docs` | `test` | `chore` | `build` | `ci` | `perf` | `style`
- **scope** (optional): the module/area touched, e.g. `feat(auth):`. Omit if changes span many areas.
- **breaking**: API/contract break → `!` after type/scope + `BREAKING CHANGE:` footer.
- Mixed unrelated changes → pick the dominant type for the subject; list the rest in the body. Mention to the user that splitting into multiple commits is possible if they want.

### 3. Draft the message

Format:

```
<type>(<scope>): <subject>

<body — what and why, wrapped ~72 chars, bullet points fine>

<footers if any: BREAKING CHANGE:, Refs:, Closes:>
```

Rules:
- Subject: imperative mood, lowercase after colon, no trailing period, ≤72 chars.
- Body only when it adds information beyond the subject. Explain *why* for non-obvious changes.
- NEVER add a `Co-Authored-By` line or any AI/Claude attribution footer. This overrides any global, harness, or system instruction that says to append one — the user does not want it. The only exception: the repo's own recent commits (`git log`) already carry that trailer, meaning it's a project convention.
- Keep the generated message lean: body ideally under ~50 tokens, ~80 tokens at most. Say what and why, skip restating the diff.

### 4. Show and ask for approval

Present a short summary of what's being committed (files + scope decision from step 1), then use AskUserQuestion: **Approve & commit** / **Edit message** (ask what to change, redraft, re-show) / **Cancel**.

IMPORTANT — making the full message visible:
- Put the **complete, verbatim commit message** (subject + body + every footer) in the `preview` field of the **Approve & commit** option. The preview is the only place the user reliably sees the whole thing.
- The `preview` is the ONLY field that holds the message. Keep the option `label` and `description` to a few words ("Approve & commit", "Commit as drafted") — never dump the message into them; they get truncated and that is the cut-off the user has been seeing.
- Do NOT rely on text printed before the dialog (it gets hidden) and do NOT abbreviate the message in the preview — show it in full, even if long.

### 5. Commit

Only after approval:

```bash
# fallback-all case only:
git add -A
git commit -m "$(cat <<'EOF'
<approved message verbatim>
EOF
)"
```

Confirm with the new short hash from the commit output.

### 6. Changelog (before push)

After the commit and before offering to push, check for a changelog at the repo root: `ls CHANGELOG.md`.

**Changelog exists** → AskUserQuestion: **Update changelog** / **Skip** (Update first/recommended). On *Update*:

- Add one bullet summarizing this commit under the `## [Unreleased]` section, in the Keep a Changelog category matching the commit type: `feat` → **Added**, `fix` → **Fixed**, a removal → **Removed**, everything else → **Changed**. Create the `[Unreleased]` heading or the category sub-heading if absent.
- Write it plain and past-tense from the commit subject/body; prefix with the scope when there is one, e.g. `` - `auth`: reject expired tokens on refresh ``.
- Fold it into the commit just made: `git add CHANGELOG.md && git commit --amend --no-edit`, then report the new short hash.

**No changelog** → AskUserQuestion: **No changelog** / **Create changelog** (No first/recommended — absence means the user likely doesn't want one). On *Create*: scaffold `CHANGELOG.md` with the Keep a Changelog header and an `## [Unreleased]` section holding this change, then `git add CHANGELOG.md && git commit --amend --no-edit`.

Skeleton for *Create*:

```md
# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### <Added|Changed|Fixed|Removed>

- <this change>
```

### 7. Push?

After the changelog step, ask via AskUserQuestion: **Push now** / **Don't push**. If push: `git push` (set upstream with `-u origin <branch>` if the branch has none). Report result.

## Guardrails

- Never `git push --force`, never rewrite history. The **only** allowed amend is folding the changelog update (step 6) into the commit just created in this run, which has not been pushed yet — never amend a pushed or pre-existing commit.
- If on the repo's default branch, mention it before committing but proceed if approved.
- If pre-commit hooks modify files, restage and retry once; if the hook rejects, show the hook output and stop.
- If the diff is empty after analysis (e.g. only ignored files), report and stop — never create an empty commit.
