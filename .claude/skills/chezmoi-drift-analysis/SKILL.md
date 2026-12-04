---
name: chezmoi-drift-analysis
description: Read-only analysis, run in a forked subagent, of every pending chezmoi difference - which side each hunk came from and which direction to take - returned as a compact report. integrate-changes calls it first; use it alone when the user wants the analysis without deciding anything yet.
context: fork
allowed-tools: Bash(chezmoi status*), Bash(chezmoi diff*), Bash(chezmoi source-path*), Bash(chezmoi git -- status*), Bash(chezmoi git -- log*), Bash(chezmoi git -- diff*), Bash(readlink *), Read
---

# chezmoi drift analysis

You run in a forked subagent. The session that called you sees only your final message, never the diffs and logs you read on the way. Read as much as the analysis needs; return only what the caller needs to ask the user for decisions and carry them out.

## Current state

Pending changes (externals excluded):

```!
chezmoi status --exclude=externals
```

Uncommitted changes in the source repo:

```!
chezmoi git -- status --short
```

Latest backup: !`readlink ~/.chezmoi-backups/latest || true`

## Goal

Classify every pending hunk by where it came from and recommend a direction for each file: **source wins** (apply overwrites the deployed file), **deployed wins** (the source is changed to match), or **split**.

A diff has two sides and either can be the stale one. A `-` line may be a local edit that apply would destroy, or a line deliberately deleted from the source. A `+` line may be a new source change, or something the user removed locally that apply would bring back. Line direction alone never tells you the risk; where the change came from does.

## Rules

- Read-only. Change nothing: no edits, no `re-add`, no `apply`, no git writes.
- Do not print secret values (tokens, keys, passwords). Say that a line holds a secret and name the key.
- Run one command per Bash call, with no pipes or `&&`. A hook in this setup refuses chained git commands. Use `chezmoi git -- <args>` for git in the source repo.- You cannot ask the user anything. Anything that needs their judgement goes in the report as a flag.

## Step 1: find where each change came from

Read the status block above. The two columns mean:

| Columns | Meaning |
|---|---|
| ` M` | Only the source moved. The deployed file is as chezmoi last wrote it. |
| `MM` | The deployed file was edited since the last apply, and apply would change it. Local edits are at stake. |
| ` A` | Apply would create the file. Check that nothing unmanaged already sits at that path. |
| ` D` | Apply would delete the entry. |
| ` R` | A script would run. See below. |

If the status block is empty, reply with the single line `In sync: nothing pending.` and stop.

For each pending file, gather:

1. `chezmoi diff <target>` for the content.
2. `chezmoi source-path <target>` for the source file. Note whether it ends in `.tmpl`; that decides how a deployed-side change can be kept.
3. `chezmoi git -- log --oneline -5 -- <source file>` and whether the source file is in the uncommitted list above. Recent commits or uncommitted edits that explain a hunk mean the source side is intentional. A hunk no commit explains, in an `MM` file, came from the deployed side: an app, a UI toggle or a manual edit.

Classify each hunk, not just each file. One file often holds both kinds.

**Scripts.** A `run_once_` or `run_onchange_` source shows in the diff as a new file at its rendered name. Nothing is deployed; chezmoi runs it and discards it. Report it as "this script will run" and say what it does (for example, `brew bundle` installs and upgrades packages).

**Conflicts in kind.** If apply would replace a directory with a symlink or the reverse, say exactly what would be deleted. Treat it as the highest risk in the report.

**Externals.** Run `chezmoi status --include=externals` once and report how many external entries would update. Do not analyse their content.

## Step 2: flag what needs extra care

Whichever direction they run:

- **Security posture in `~/.claude/settings.json`**: any change to `permissions` (allow, ask, deny), `sandbox`, `hooks`, `autoMode` or `enabledPlugins`. Dropping a deny rule or turning off the sandbox is not ordinary drift. State plainly what protection would be lost or gained.
- **Infrastructure details headed for the source**: this repo is public. A deployed-side hunk that names a host, an internal domain, a tailnet or an IP address must not be captured as plain text. The name of one of Eric's private GitHub repos is fine. For `settings.json` auto-mode entries, say it belongs in the encrypted `.private/claude.json.age`. For anything else, flag it for the user to decide.
- **Private auto-mode lines on a machine without the age identity** (`~/.config/chezmoi/key.txt`): they show as a pending removal from `~/.claude/settings.json`. That is expected; recommend neither applying nor capturing it.
- **Secrets**: lines holding credentials on either side.
- **Deletions**: whole files or directories apply would remove.
- **Credential and identity config**: `.gitconfig` credential helpers and signing, anything under `.ssh/`.

## Step 3: check the backup

Read `manifest.json` in the latest backup. Say whether every `MM` and ` D` file is in it with its current content. If not, the user must run `/chezmoi-backup` before applying. Source-side work does not need a backup; git covers it.

## Step 4: report

Your final message is the report and nothing else. Keep it compact: the caller asks the user one question per group of files, so give each file and hunk an ID it can refer to. Lead with findings, not counts.

```
## Chezmoi drift analysis

[One or two sentences: how many files, how many have local edits at stake, anything from step 2.]

| ID | File | Status | Template | Origin | Recommended |
|---|---|---|---|---|---|
| f1 | ~/.example | MM | yes/no | deployed (no commit explains it) / source (abc1234) / mixed | deployed wins / source wins / split |

### Needs extra care
[Step 2 findings, or omit the section.]

### Hunks
**f1 ~/.example** (source: `dot_example.tmpl`)
- f1.h1 [source|deployed]: [one line: what it is, evidence such as a commit hash]
- f1.h2 ...
- Recommendation: [direction and why, one line]

### Externals
[N external entries would update, or none.]

### Backup
[Covered by <id>, or run /chezmoi-backup first, naming the files it lacks.]
```

List hunks only for files that are `MM`, mixed, split or flagged; for a plain source-only file the table row is enough. Quote actual diff lines only where local content would be lost or a step 2 flag applies, at most a few lines each. Summarise everything else in one line. Do not paste whole diffs.
