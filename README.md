# code-review-and-tests

A small team of AI subagents that first records what you asked for (a spec file per feature), reviews a Node.js project, writes tests, lists every problem in one place, and fixes them one at a time while you approve each fix.

| Agent | Does |
|---|---|
| test-writer | Turns the spec's rules and edge cases into `node --test` tests in `<tool-dir>/code-review-and-tests_data/tests/`, reports failing ones |
| static-reviewer | Reads the code for intent mismatches (code ≠ what you asked), logic, security, speed, messy code, and dependency problems |
| findings-lister | Merges both into `<tool-dir>/code-review-and-tests_data/FINDINGS.md` + `findings.json` |
| fixer | Fixes ONE finding, adds a regression test in the data folder, shows the diff |

`SKILL.md` is the orchestrator that runs them in order. At the start of a review it asks what the feature should do and/or summarizes the requirements already in the conversation, then writes that spec to `.cursor/prompts/<feature>.md` in Cursor or `.claude/prompts/<feature>.md` in Claude Code.

## Install

The skill is installed **per project**. Paths below are relative to the project root. Each tool uses only its own folder: Cursor and Grok Build always use `.cursor/`, Claude Code always uses `.claude/`.

You need Node 18 or newer on your `PATH`. Unpack this skill package so you have a folder that contains `SKILL.md`, `agents/`, `scripts/`, `templates/`, `install.sh` and `install.ps1`. Call that folder `<skill-package>` below.

### Option 1: Let the AI install it (easiest)

Copy this prompt into the Grok Build, Cursor or Claude Code chat, and attach or point at the unpacked skill package:

```text
Install the "code-review-and-tests" skill into this project from the unpacked skill package.

1. Find the unpacked package folder (it contains SKILL.md, agents/, scripts/, templates/, install.sh and install.ps1). If you cannot find it, ask me.
2. Detect which tool you are running in: Cursor or Grok Build -> .cursor/ ; Claude Code -> .claude/. If you cannot tell, ask me.
3. Run the installer from the package folder against this project's root: install.sh on macOS/Linux, or install.ps1 in PowerShell on Windows, passing the project root and the tool (cursor, claude). If you cannot run it, copy the files by hand as listed in the README "Option 3: Manual" section.
4. Do not edit .gitignore. The skill does not add ignore lines.
5. Do not overwrite an existing agent file in .cursor/agents/ or .claude/agents/ that has different content; skip it and tell me.
6. Verify: list the installed files; run "node --check" on the installed scripts/check-findings.mjs; confirm .gitignore was not changed.
7. Report what you installed, what you skipped, and the verification results. Remind me to restart the tool.
```

### Option 2: One command

Run these from the project root, with `<skill-package>` replaced by the unpacked package folder. The installer's first argument is the project folder (`.` = the current folder), the second is the tool: `cursor` (default, also for Grok Build), `claude`, or `both`.

**Windows (PowerShell)**
```powershell
# Cursor / Grok Build
& "<skill-package>\install.ps1" . cursor

# Claude Code
& "<skill-package>\install.ps1" . claude

# Both tools
& "<skill-package>\install.ps1" . both
```

**macOS / Linux (bash)**
```bash
# Cursor / Grok Build
bash <skill-package>/install.sh . cursor

# Claude Code
bash <skill-package>/install.sh . claude

# Both tools
bash <skill-package>/install.sh . both
```

**Keep a copy:** keep the unpacked package, then run its installer in each project.

```bash
# later, from a project root (macOS / Linux):
bash <skill-package>/install.sh . cursor
# Windows (PowerShell):
& "<skill-package>\install.ps1" . cursor
```

What the installer does:
- Checks that Node 18+ is available.
- Copies the skill and agents into the right folders (see Option 3).
- Does not edit `.gitignore`.
- Leaves an existing agent file alone if it has the same name but different content, and tells you. Use `-Force` / `--force` to overwrite it.
- Is safe to run again: nothing is duplicated.

### Option 3: Manual

Copy these files from the unpacked package into the project:

**Cursor / Grok Build**
```text
SKILL.md                    -> .cursor/skills/code-review-and-tests/SKILL.md
templates/                  -> .cursor/skills/code-review-and-tests/templates/
scripts/                    -> .cursor/skills/code-review-and-tests/scripts/
agents/test-writer.md       -> .cursor/agents/test-writer.md
agents/static-reviewer.md   -> .cursor/agents/static-reviewer.md
agents/findings-lister.md   -> .cursor/agents/findings-lister.md
agents/fixer.md             -> .cursor/agents/fixer.md
```

**Claude Code**
```text
SKILL.md                    -> .claude/skills/code-review-and-tests/SKILL.md
templates/                  -> .claude/skills/code-review-and-tests/templates/
scripts/                    -> .claude/skills/code-review-and-tests/scripts/
agents/test-writer.md       -> .claude/agents/test-writer.md
agents/static-reviewer.md   -> .claude/agents/static-reviewer.md
agents/findings-lister.md   -> .claude/agents/findings-lister.md
agents/fixer.md             -> .claude/agents/fixer.md
```

Notes:
- The `tools:` line in each agent file limits what the agent can use in Claude Code. Cursor ignores that line, so there "never edit app code" is an instruction only.
- The agent files must sit directly in the `agents/` folder, not inside the skill folder, or they won't load as subagents.
- If you use both tools on one project, install both sets (`both`). Each keeps its own spec (`.cursor/prompts/` and `.claude/prompts/`); they are not shared.

### Check it works

1. Restart Cursor / Grok Build / Claude Code so it loads the new files.
2. Ask: "Review this code and add tests".
3. The orchestrator should ask what the feature should do (or summarize the conversation) and then write `.cursor/prompts/` in Cursor / Grok Build, or `.claude/prompts/` in Claude Code, once there is a stated spec.
4. Confirm the install did not change `.gitignore`. The prompts folder may appear in `git status`.

### Update

Run the update in each project that already has an older copy. The installer refreshes `SKILL.md`, templates, and scripts. Saved specs and generated review output stay in place.

Use `-Force` in PowerShell, or `--force` on macOS / Linux. Without that flag, an agent file that differs from the new one is kept, so the old agent instructions stay.

The installer does not edit `.gitignore`. Lines an older install already added stay until you remove them.

**Windows (PowerShell), from the project root**

```powershell
# Cursor / Grok Build
& "<skill-package>\install.ps1" . cursor -Force

# Claude Code
& "<skill-package>\install.ps1" . claude -Force

# Both tools
& "<skill-package>\install.ps1" . both -Force
```

**AI agent**

Copy this prompt into the Grok Build, Cursor, or Claude Code chat:

```text
Update the "code-review-and-tests" skill in this project from the unpacked skill package.

1. Find the unpacked package folder (it contains SKILL.md, agents/, scripts/, templates/, install.sh and install.ps1). If you cannot find it, ask me.
2. Detect which tool you are running in: Cursor or Grok Build -> .cursor/ ; Claude Code -> .claude/. If both are already installed, update both. If you cannot tell, ask me.
3. Run the installer from the package folder against this project's root, with force so changed agent files are replaced: install.ps1 on Windows PowerShell with -Force, or install.sh on macOS/Linux with --force. Pass the project root and the tool (cursor, claude, or both).
4. Do not edit .gitignore. Leave any lines an older install already added.
5. Do not delete saved specs in <tool-dir>/prompts/ or generated output in <tool-dir>/code-review-and-tests_data/.
6. Verify: list the updated files; run "node --check" on the installed scripts/check-findings.mjs; confirm the four agent files match the package copies; confirm .gitignore was not changed.
7. Report what you updated, what you skipped, and the verification results. Remind me to restart the tool.
```

After the update, restart Cursor, Grok Build, or Claude Code.

Old `tests/`, `reports/`, `FINDINGS.md`, and `findings.json` files at the project root are not moved. New runs write under `.cursor/code-review-and-tests_data/` or `.claude/code-review-and-tests_data/`.

### Uninstall

Delete these, depending on the tool:

- Cursor / Grok Build: `.cursor/skills/code-review-and-tests/` and the four agent files in `.cursor/agents/`.
- Claude Code: `.claude/skills/code-review-and-tests/` and the four agent files in `.claude/agents/`.
- Optional: the saved specs in `.cursor/prompts/` and `.claude/prompts/`, the generated output in `.cursor/code-review-and-tests_data/` and `.claude/code-review-and-tests_data/`, and any `.gitignore` lines an older install added.

## Spec

- **Written at review start** to `<tool-dir>/prompts/<feature>.md` (`.cursor` or `.claude`). The orchestrator asks what the feature should do, and/or summarizes the requirements already in the conversation, then writes the file. Ids (`P-001`, `P-002`, ...) never repeat in the folder. `_index.json` says which feature is active and has a one-line description of each feature.
- **If you give nothing** and the conversation has no requirements, the review continues with no stated spec. The agents then judge by names, docs and callers.
- **File shape:** frontmatter, **Carry-over context**, **Requirements & decisions so far**, **Prompt log** (entries `### P-001 · <time> · orchestrator`). See `templates/prompt-log.template.md`.

## Run

- Whole flow: *"Review this code and add tests"*, or */code-review-and-tests*.
- Just one agent: *"Use the test-writer subagent on src/excuses.js"*.
- Fix one problem: *"Use the fixer subagent on F-002"*.

Tests, review reports, `FINDINGS.md`, and `findings.json` are written under `.cursor/code-review-and-tests_data/` (Cursor / Grok Build) or `.claude/code-review-and-tests_data/` (Claude Code). The skill does not add those paths to `.gitignore`.

The flow always stops after `<tool-dir>/code-review-and-tests_data/FINDINGS.md` so you can choose what to fix. Each fix waits for your approval.

## Needs

Node 18+ (`node --test`), npm, and git (for parallel fixes in worktrees; without git, fixes run one at a time). `scripts/check-findings.mjs` checks `<tool-dir>/code-review-and-tests_data/findings.json` with no installs. Tools like eslint, tsc, semgrep, and depcheck are used only if already installed.
