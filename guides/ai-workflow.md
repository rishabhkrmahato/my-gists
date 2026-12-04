[← Back to my-gists Index](../README.md)

# Dual-Agent AI Workflow (`Web Architect` + `Local Builder`)

A clean division of labor for coding and repo maintenance: use **Gemini** as an architect that plans and reviews without touching your disk, and **Antigravity IDE** as the local builder that reads files, executes Blueprints, and verifies changes.

---

## Overview — The Dual-Agent Split

| Role | Environment | Responsibilities |
| :--- | :--- | :--- |
| **Web Architect** | Gemini (Web) | High-level planning, trade-offs, Blueprint authoring, and diff reviews. Never touches local disk. |
| **Local Builder** | Antigravity IDE | Reads local files, executes Blueprints, runs tests/checks, and keeps `AI_CONTEXT.md` updated. |

---

## Setup & Helper Scripts

- [`scripts/ctx.ps1`](../scripts/ctx.ps1) — Packs `AI_CONTEXT.md`, git status, recent commits, tracked/untracked file list, and any requested files into a Markdown Context Pack on your clipboard (`512 KB` clipboard cap).
- [`scripts/export-diff.ps1`](../scripts/export-diff.ps1) — Exports staged, unstaged, and untracked changes (or commit/branch ranges) as `.diff` patches or structured `*_ai.md` bundles (`-AI`) with full-function context and noise filtering.

Both scripts are **Windows PowerShell 5.1 compatible** and designed to live in a `_bin\` folder on your Windows `PATH` (invoked via lightweight `ctx` / `exportdiff` wrappers).

> [!IMPORTANT]
> **Source of Truth (Manual Snapshot):** Your local `_bin\` folder is the live runtime copy used day-to-day. The copies in `my-gists/scripts/` are **manual backup snapshots**—update them whenever meaningful edits are made to `_bin\`.

---

## The Daily Loop

1. **Pack context:** Run `ctx` inside the target repo (or `ctx <repo> [file ...]`) to copy `AI_CONTEXT.md`, git status, file tree, and requested files to your clipboard.
2. **Summon Architect:** Open Gemini, summon **`@chief-architect`** *(note: `@` is used to summon Skills in Gemini, replacing `/`)*, and paste the context pack.
3. **Lock the plan:** Discuss options, edge cases, and trade-offs until the design is solid.
4. **Generate Blueprint:** Send **`WRITE THE BLUEPRINT`** — Web Architect outputs the execution spec as a **downloadable `.md` file** *(never a raw chat code block, preventing nested backtick rendering breaks)*.
5. **Execute locally:** Hand the downloaded `.md` Blueprint to the Local Builder to apply edits, verify checks, and update `AI_CONTEXT.md`.
6. **Review diff:** Run `exportdiff -AI` to copy the formatted diff bundle to your clipboard, then send it to Web Architect with **`REVIEW THIS DIFF`**.
7. **Commit & push:** Once approved, commit and push your changes cleanly.

---

## Rules of Thumb

- **Secret hygiene:** Never paste API keys, tokens, or `.env` values into prompts or `AI_CONTEXT.md`—list environment variable **names only**.
- **Context freshness:** Always update `AI_CONTEXT.md` whenever files, structure, or repo quirks change so the next `ctx` bundle stays accurate.
