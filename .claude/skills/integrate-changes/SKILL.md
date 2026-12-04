---
name: integrate-changes
description: Work out, file by file, whether pending chezmoi differences should be applied to the home directory or folded back into the source, then carry out the source-side half. Use when `chezmoi diff` or `chezmoi status` shows pending changes, before any `chezmoi apply`, or when the user asks to integrate, reconcile or review chezmoi drift.
allowed-tools: Skill(chezmoi-drift-analysis), Bash(chezmoi status*), Bash(chezmoi diff*), Bash(chezmoi source-path*), Bash(chezmoi git -- status*), Bash(chezmoi re-add*), Bash(chezmoi decrypt*), Bash(chezmoi encrypt*), Read, Edit, AskUserQuestion
---

# /integrate-changes

## Goal

Every pending file ends in one of two states: the deployed file matches the source because the source was right, or the source was changed to match the deployed file because the deployed file was right. Nothing is left as unexplained drift.

The analysis runs in a forked subagent so its diffs and git logs stay out of this session. Here you only ask for decisions and edit the source.

## Rules

- Never run `chezmoi apply`, with or without targets. The user runs it. Give them the exact command.
- Never use `--force`.
- Change the source (edits, `chezmoi re-add`) only after the user has chosen a direction for that file.
- Do not print secret values (tokens, keys, passwords). Say that a line holds a secret and name the key.
- Run one command per Bash call, with no pipes or `&&`. A hook in this setup refuses chained git commands. Use `chezmoi git -- <args>` for git in the source repo.- Do not redo the analysis here. Run `chezmoi diff <target>` only for a file whose source you are about to edit, and once more to verify it.

## Step 1: analyse

Invoke the `chezmoi-drift-analysis` skill with the Skill tool. If this session already has a report from it and nothing has changed since (no apply, no source edit), reuse that report instead.

If it reports everything in sync, say so and stop.

## Step 2: report

Show the user the analysis report, trimmed if it is long but keeping the table, "Needs extra care", any quoted lines where local content would be lost, and the backup line.

## Step 3: get decisions

Ask with AskUserQuestion, recommended option first. Group files that share an origin and a recommendation into one question (for example, "f1, f3 and f4 changed only in the source: apply all?"). Ask about a file on its own when it has mixed hunks or a flag in "Needs extra care". The directions are:

- **Source wins**: apply will overwrite the deployed file.
- **Deployed wins**: the source is changed to match the deployed file.
- **Split**: some hunks each way. Ask which, by hunk ID.
- **Leave for now**: no change. Record it in the summary as still open.

## Step 4: carry out the source-side half

For each file where the deployed side wins, fully or for some hunks:

- **Plain file** (no `.tmpl`): `chezmoi re-add <target>` when the whole file wins. For a split, run `chezmoi diff <target>` and edit the source file by hand.
- **Template**: `re-add` will not overwrite templates. Run `chezmoi diff <target>`, then edit the `.tmpl` source by hand so it renders the wanted content, keeping the template logic (conditionals, variables) intact. Do not paste rendered values over template expressions.
- **Home directory paths**: a captured line that contains a literal home path (`/Users/<name>/...`) is written into the source as `~`, `$HOME` or `{{ joinPath .chezmoi.homeDir "..." }}`, whichever the reading program accepts, never as the literal. See "Never hard-code a home directory" in `CLAUDE.md`.
- **Private auto-mode entries**: `autoMode.allow` and `autoMode.environment` lines that describe the homelab live in `.private/claude.json.age` as JSON (`autoModeAllow`, `autoModeEnvironment`), and the settings template splices them in after the public entries. To add or change one, decrypt to the scratchpad with `chezmoi decrypt`, edit the JSON there, and write it back with `chezmoi encrypt -o .private/claude.json.age <file>`. Never put the decrypted file in the source directory. The user can instead run `chezmoi edit-encrypted .private/claude.json.age` themselves. This only works on a machine that has `~/.config/chezmoi/key.txt`; without it the private lines show as a pending removal that must not be applied or captured.
- Infrastructure details the analysis flagged for anything other than auto-mode entries: ask the user before writing them anywhere.
- `chezmoi merge <target>` opens an interactive merge tool. Do not run it; mention it if the user would rather merge by hand.

Then verify with `chezmoi diff <target>`. A file where the deployed side won outright should show no diff. A split file should show only the hunks the user chose to apply.

## Step 5: hand over

Finish with:

1. What was changed in the source, per file.
2. The exact apply command for the files where the source wins, one target per file, never a bare `chezmoi apply` unless every pending file was approved:
   `chezmoi apply ~/.zshrc ~/.gitconfig`
   If the analysis said the backup does not cover a file being applied, put `/chezmoi-backup` before it.
3. The source repo's uncommitted files (`chezmoi git -- status --short`), and an offer to commit.
4. Anything left open.
5. `/chezmoi-undo <backup id>` as the way back.
