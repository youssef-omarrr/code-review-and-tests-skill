---
name: code-review-and-tests
description: Run a team of subagents that first build a per-feature spec from what the user asked for, write node --test unit tests, do a static review (intent mismatch, logic, security, performance, maintainability, dependencies), merge everything into one ranked findings list, and then fix one finding per fixer after a human approves. Use when asked to "review this code", "audit this repo", "find bugs", "add tests", or "fix the findings" in a Node.js / JavaScript / TypeScript project.
---

# Code review + tests (multi-agent)

Code that works can still hide bugs. Tests show what happened on the paths we ran. Static review helps us think about the paths we did not run. This skill uses both, then fixes problems one at a time, with a human approving each fix.

You are the **orchestrator**. You don't review or fix code yourself. You start the subagents, pass them context, and stop at the approval gate.

## Which folder: `.cursor/` or `.claude/`

The tool you run in decides, always. In this skill, `<tool-dir>` means:

- **Cursor** (also Grok Build's Cursor setup): `.cursor/` → spec in `.cursor/prompts/`, skill in `.cursor/skills/`, agents in `.cursor/agents/`, generated output in `.cursor/code-review-and-tests_data/`.
- **Claude Code**: `.claude/` → spec in `.claude/prompts/`, skill in `.claude/skills/`, agents in `.claude/agents/`, generated output in `.claude/code-review-and-tests_data/`.

The two spec folders are separate; never read or write the other tool's folder.

## Generated output: `<data>`

Anything this skill creates for tests, reviews, and findings lives in `<tool-dir>/code-review-and-tests_data/`. Call this `<data>` below:

- Cursor / Grok Build: `.cursor/code-review-and-tests_data/`
- Claude Code: `.claude/code-review-and-tests_data/`

Keep tests, reports, `FINDINGS.md`, and `findings.json` in that folder, not at the project root and not in the project's own `test/` or `tests/` folder. Do not edit `.gitignore`. Do not commit `<data>` unless the user asks.

```text
<data>/
  tests/                 *.test.js (or *.test.mjs / *.test.ts)
  reports/
    tests.json
    static-review.json
    fixes/F-001.json
  FINDINGS.md
  findings.json
```

Run the skill tests with `node --test "<data>/tests/**/*.test.js"` (use `*.test.mjs` or `*.test.ts` when those are the files you wrote). `node --test` with no path skips folders whose names start with `.`. A bare folder path can fail on newer Node, so pass a glob or the test files. From a test file, import app code with a path that climbs back to the project root (from `<data>/tests/` that is `../../../src/...`).

## The spec (written at review start)

At the start of a review, **you** (the orchestrator) build the spec and write it into `<tool-dir>/prompts/<feature>.md`, with `_index.json` naming the `active` feature and a one-line `description` of each feature. Reviewers use that file to judge logic against what the user actually asked for.

- **Ask and/or summarize.** Ask the user what the feature should do (requirements, acceptance criteria, or past prompts they still have). Also summarize any stated requirements already in the current conversation. Use both when both exist. A later statement beats an earlier one.
- **Write the file.** Pick a short feature slug (from the user's name for the work, the git branch if it is not `main`/`master`/`develop`/`dev`/`trunk`, or `general`). Create `<tool-dir>/prompts/` if needed. Write `<feature>.md` in the format of `templates/prompt-log.template.md`: frontmatter, **Carry-over context**, **Requirements & decisions so far**, **Prompt log**. Give each pasted or quoted user statement an id (`P-001`, `P-002`, ... unique across the whole folder). Put the distilled rules, edge cases, decisions and acceptance criteria in **Requirements & decisions so far**, each with its source id. Write `_index.json` (`version`, `active`, `lastId`, `features`) so the subagents can find the file.
- **Reuse.** If `<tool-dir>/prompts/_index.json` already exists, read it. If the user asks to review a different feature, use that feature's file (match by its description) and update it with anything new from this conversation. If the file is already a clean summary, you can keep it.
- **No stated spec.** If the user gives nothing and the conversation has no requirements, do not invent a spec. Carry on and tell the user the review has no stated spec; the subagents then judge by names, docs and callers.

File format: `templates/prompt-log.template.md`.

## The team

| Agent | File | Job | Edits app code? |
|---|---|---|---|
| test-writer | `agents/test-writer.md` | Writes `node --test` tests in `<data>/tests/`, runs them, reports failures | No |
| static-reviewer | `agents/static-reviewer.md` | Reads the code without running it, checks dependencies | No |
| findings-lister | `agents/findings-lister.md` | Merges both reports into one ranked list | No |
| fixer | `agents/fixer.md` | Fixes exactly ONE finding | Yes, only the files the finding lists |

The `tools:` line in each agent file limits tools in Claude Code. Cursor ignores it (Cursor only has `readonly`, which would also stop the agents writing their reports), so in Cursor "don't edit app code" is an instruction, not a hard limit.

## Flow

```mermaid
flowchart TD
    P[(.cursor or .claude/prompts/feature.md<br/>written by the orchestrator at review start)] -.spec.-> B
    A[User: review this code] --> Q[Ask for requirements / summarize the conversation]
    Q --> B[Orchestrator: write the spec + find scope]
    B --> C[test-writer]
    B --> D[static-reviewer]
    P -.spec.-> C
    P -.spec.-> D
    C -->|<data>/reports/tests.json| E[findings-lister]
    D -->|<data>/reports/static-review.json| E
    E -->|<data>/FINDINGS.md + <data>/findings.json| V[check-findings.mjs]
    V -->|problems| E
    V -->|OK| G{Human reviews FINDINGS.md}
    G -->|approves F-001, F-003...| H[Plan batches: depends_on + same-file rule]
    G -->|wont-fix| W[Mark wont-fix]
    H --> I1[fixer F-001]
    P -.spec_reference.-> I1
    H --> I2[fixer F-003]
    I1 -->|diff| J{Human approves each diff}
    I2 -->|diff| J
    J -->|yes: merge, status fixed| K[Re-run node --test + summary]
    J -->|no: discard, status open| G
```

## Steps

1. **Scope.** If the user names files, a PR, or a branch, use those (`git diff <base>...HEAD` for a branch). Otherwise use the whole repo. Note the Node version (`node --version`), module type (`"type"` in `package.json`), whether it is TypeScript, and the test command the project already uses (`"test"` script, existing `test/` or `tests/` folder).
   - **No `package.json`:** tell the subagents; dependency checks are skipped and tests use `.mjs` files.
   - **No git repo:** say so. Fixers then run one at a time in this folder (no worktrees), and you show before/after snippets instead of `git diff`.
   - **The skill's own files** (templates, scripts) are in `<tool-dir>/skills/code-review-and-tests/`. Call this `<skill>` below and give the full paths to subagents, because they don't run from the skill folder.
   - **Create `<data>`** if it is missing (`tests/` and `reports/fixes/` inside it). Give every subagent the full path of `<data>`.
2. **Build the spec.** Ask the user what the feature should do, and/or summarize the stated requirements from the current conversation. Write the result to `<tool-dir>/prompts/<feature>.md` (and `_index.json`) in the format of `templates/prompt-log.template.md`. If a spec file for this feature already exists, update it with anything new. If the user gives nothing and the conversation has no requirements, carry on and tell the user the review has no stated spec. Pass the spec path (or "no stated spec") to every subagent.
3. **Run test-writer and static-reviewer in parallel.** Give each one the scope, the project facts from step 1, and the spec path from step 2. They don't depend on each other.
4. **Run findings-lister** after both finish. If one report is missing, run it on the one that exists and say so.
   Then check its output: `node <skill>/scripts/check-findings.mjs <data>/findings.json`. If it prints problems, send them back to findings-lister to fix. Don't show the list to the human until it passes.
5. **Stop. Show the human `<data>/FINDINGS.md`.** Ask which findings to fix and which are `wont-fix`. Do not start any fixer before this answer.
6. **Plan fixer batches** for the approved findings (see rules below). Set `wont-fix` on the ones the human declined.
7. **Launch one fixer per finding.** Pass the finding id, the full path to `<data>/findings.json`, and (in parallel mode) the worktree folder plus the full path of `<data>/reports/fixes/` in the main checkout. Show each fixer's app-code diff, and the test file changes (`git diff` may not show them if they are untracked), and wait for approval.
   - **Approved:** commit the app-code change on the fix branch, merge (see rules below), copy any updated tests from the worktree back into the main checkout `<data>/tests/`, and set the finding to `fixed` in `<data>/findings.json`.
   - **Rejected:** throw the change away (`git checkout -- .` in that worktree, or remove the worktree and branch) and set the finding back to `open` (or `wont-fix` if the human says so). Leave the tests in `<data>` as they were before that fixer.
8. **Finish.** Run `node --test "<data>/tests/**/*.test.js"` (and the project's own test command, if it has one) and give a short summary: fixed, still open, wont-fix, and test results before vs after.
   - Tests for `wont-fix` findings still fail on purpose. Ask the human whether to keep them failing or mark them `{ todo: 'F-004 wont-fix' }`. Never delete them. They stay in `<data>` and are never committed.
   - To check the fixes, run the whole flow again (step 3 onward). The old reports are stale after fixes, so test-writer and static-reviewer write new ones, and findings-lister keeps the old ids and statuses (see `agents/findings-lister.md`). If the user adds new requirements, update the spec file first.

## Rules for running fixers in parallel

- **depends_on first.** A finding waits until every id in its `depends_on` list is `fixed`.
- **Same file = one after another.** If two findings share any file in `files_allowed`, run them in sequence (higher severity first).
- **Independent findings can run in parallel.** Give each fixer its own git worktree. A worktree only has **committed** files. If `<data>` is not in the worktree, copy it in after creating the worktree, so the fixer can run the tests against that worktree's code:
  ```bash
  git switch -c review/<feature>          # once, after the human says OK
  git worktree add ../fix-F-001 -b fix/F-001 review/<feature>
  # then copy <data> into the worktree (same relative path)
  ```
  The prompts folder and the main checkout `<data>` are not committed, so they are **not** in the worktree until you copy the tests. Findings, reports, and the spec file stay in the main checkout. That is why the fixer gets full paths to them there. The fixer edits tests in the **worktree** copy of `<data>/tests/`, so imports resolve to the worktree's source.
  After the diff is approved: commit the app-code change in the worktree, copy updated tests back to the main checkout `<data>/tests/`, then in the main checkout run `git merge fix/F-001` (on `review/<feature>`), `git worktree remove ../fix-F-001` and `git branch -d fix/F-001`. If the merge conflicts, stop and ask the human. Never `git add` anything under `<data>`.
- **A finding with `depends_on` starts only after its dependencies are merged**, and its worktree is created from the branch that has them.
- **One writer for findings.json.** In parallel mode, fixers write their result to `<data>/reports/fixes/<id>.json` in the main checkout and do not edit `findings.json`. You (the orchestrator) copy each result's status into `<data>/findings.json` after merging. When a single fixer runs alone in the main checkout, it may update its own entry in `<data>/findings.json` directly.
- If unsure whether two findings overlap, run them in sequence.

## Shared file layout

```text
<project>/
  .cursor/                  Cursor only (Claude Code: .claude/, see below)
    skills/code-review-and-tests/   SKILL.md, scripts/, templates/
    agents/                 test-writer.md, static-reviewer.md, findings-lister.md, fixer.md
    prompts/                spec written at review start (do not commit unless the user asks)
      _index.json           active feature, lastId, each feature's file, description, status, updated
      <feature>.md          carry-over, requirements summary, prompt log
    code-review-and-tests_data/   tests, reports, findings (do not commit unless the user asks)
      tests/                test-writer: *.test.js files (run with node --test "<data>/tests/**/*.test.js")
      reports/
        tests.json          test-writer: results + failing tests
        static-review.json  static-reviewer: findings + tool output
        fixes/F-001.json    fixer: result of one fix (parallel mode, written to the main checkout)
      FINDINGS.md           findings-lister: human-readable table
      findings.json         findings-lister: machine-readable list (schema below)
  .claude/                  Claude Code only: same as .cursor/
    code-review-and-tests_data/   same layout as under .cursor/
```

## findings.json schema

The full JSON Schema is in `templates/findings.schema.json`, and `scripts/check-findings.mjs` checks a file against the same rules with no installs (plus: ids exist in `depends_on`, no loops, summary counts match). Short version:

```json
{
  "generated_at": "2026-12-29T15:00:00Z",
  "project": "my-app",
  "summary": { "critical": 0, "high": 1, "medium": 0, "low": 0 },
  "findings": [
    {
      "id": "F-001",
      "title": "getExcuse skips the first item (off-by-one)",
      "severity": "high",
      "category": "logic",
      "file": "src/excuses.js",
      "line": 7,
      "explanation": "Arrays start at 0, but the code reads index + 1.",
      "spec_reference": { "file": ".cursor/prompts/excuse-picker.md", "entry": "P-001", "quote": "getExcuse(i) returns excuses[i]" },
      "evidence": [
        { "type": "test", "source": ".cursor/code-review-and-tests_data/tests/excuses.test.js > getExcuse(0) returns the first excuse", "detail": "expected 'My dog ate my code', got 'Traffic was bad'" },
        { "type": "code", "source": "src/excuses.js:7", "detail": "return excuses[index + 1];" }
      ],
      "suggested_fix": "Return excuses[index].",
      "acceptance_check": { "tests": [".cursor/code-review-and-tests_data/tests/excuses.test.js"], "commands": ["node --test \".cursor/code-review-and-tests_data/tests/**/*.test.js\""] },
      "files_allowed": ["src/excuses.js", ".cursor/code-review-and-tests_data/tests/excuses.test.js"],
      "depends_on": [],
      "status": "open",
      "sources": ["test-writer", "static-reviewer"]
    }
  ]
}
```

`spec_reference` points at the spec entry (the example is from Cursor; in Claude Code the file is under `.claude/prompts/`) that defines the intended behavior. It is required when `category` is `intent-mismatch` (code does something different from what the user asked).

Severity: **critical** (security hole or data loss, fix before deploy), **high** (wrong results or crashes), **medium** (slow, fragile, or risky dependency), **low** (style, cleanup, info).

Status: `open` → `in-progress` → `fixed` (only after the human approves the diff), or `wont-fix` (human decided). A rejected fix goes back to `open`.

Category `test` is for a failing test that no static finding explains and whose right behavior is unclear (test-writer label `unsure`).

`files_allowed` always includes the test file the fixer may add or change (for example `.cursor/code-review-and-tests_data/tests/excuses.test.js`), except for dependency findings (`package.json`, lockfile).

## Ground rules for every agent

- Only the fixer edits app code, and only for one finding.
- Use only your own tool's folder (`.cursor/` in Cursor, `.claude/` in Claude Code).
- Read the spec file before judging logic. Never edit old prompt entries. Do not edit `.gitignore`. Do not commit the prompts folder or `<data>` unless the user asks.
- Write tests, reports, and findings only under `<data>`. Never put them at the project root or in the project's own test folder.
- Never weaken a test to make it pass.
- Never install packages, push, or deploy without asking the human first.
- Keep explanations plain and short.
