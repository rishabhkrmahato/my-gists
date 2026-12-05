[← Back to `my-gists` Index](../README.md)

# Dual-Agent AI Workflow (`Web Architect` + `Local Builder`)

A clean division of labor for coding and repo maintenance: pair a web chat LLM as the **Web Architect** (planning, architecture, Blueprints, and diff audits without touching your disk) with a local coding agent as the **Local Builder** (reading real files, applying Blueprints, running checks, and updating `AI_CONTEXT.md`).

Reference stack used here: **Gemini** (Web Architect Skill) + **Antigravity IDE** (Local Builder), adaptable to any web LLM + local coding agent (Cursor, Claude Code, Codex, etc.).

---

## Overview — The Dual-Agent Split

| Role | Environment | Responsibilities |
| :--- | :--- | :--- |
| **Web Architect** | Gemini (Web) / Any Web LLM | Pre-flight routing (**Traffic Cop**), high-level planning, trade-offs, unwrapped chat Blueprint authoring, and diff reviews. Never touches local disk. |
| **Local Builder** | Antigravity IDE / Any Local Agent | Inspects live files on disk, executes Blueprints, runs local/browser checks, triggers the **Escalation Gate** on high-stakes direct edits, and maintains each repo's `AI_CONTEXT.md`. |

---

## Complete Setup (Fresh Windows Machine)

### 1. Save the Helper Scripts into `_bin\`

Create a folder for personal CLI tools (for example, `%USERPROFILE%\Documents\GitHub\_bin`) and save both PowerShell 5.1-compatible scripts into it:

- [`scripts/ctx.ps1`](../scripts/ctx.ps1) — Packs `AI_CONTEXT.md`, git status, recent commits, tracked/untracked file list, and any requested files into a Markdown Context Pack on your clipboard (`512 KB` cap, secret-file guard, dynamic code fences). Set `-RootDir` or `CTX_ROOT_DIR` if your repos live outside `Documents\GitHub`.
- [`scripts/export-diff.ps1`](../scripts/export-diff.ps1) — Exports staged, unstaged, and untracked changes (or commit/branch/stash ranges) as `.diff` patches or structured `*_ai.md` bundles (`-AI`) with full-function context and noise filtering.

> [!NOTE]
> Open each linked script above, click **Raw** → `Ctrl+S` (or clone this repo and copy from `scripts/`). In `my-gists`, `scripts/` is a sanitized backup snapshot while `_bin\` holds your live runtime copies.

### 2. Create `ctx.cmd` & `exportdiff.cmd` and Add `_bin\` to User `PATH`

Create the two `.cmd` wrappers from **Template 4** below inside `%USERPROFILE%\Documents\GitHub\_bin`, then add `_bin\` to your Windows User `PATH` (in PowerShell):

```powershell
$bin = Join-Path $env:USERPROFILE 'Documents\GitHub\_bin'
New-Item -ItemType Directory -Path $bin -Force | Out-Null
$entries = @([Environment]::GetEnvironmentVariable('Path', 'User') -split ';' | Where-Object { $_ })
if ($entries -notcontains $bin) {
    [Environment]::SetEnvironmentVariable('Path', (($entries + $bin) -join ';'), 'User')
}
```

Close and reopen your terminal so Windows loads the updated `PATH`.

### 3. Install Local Builder Global Rules

Save **Template 2** below to `%USERPROFILE%\.gemini\GEMINI.md` (or your local IDE/agent's global rules file), after editing the `[EDIT ME]` sections for your machine and repos.

### 4. Create the Web Architect Skill (`@chief-architect`)

In **Gemini** → **Skills** (or your web LLM's custom instructions / project prompt), create a skill named `chief-architect` and paste **Template 1** below after filling in the `[EDIT ME]` placeholders.

### 5. Add `AI_CONTEXT.md` to Each Repo

Drop **Template 3** at the root of each repository you maintain so `ctx` and your Local Builder start every session with accurate context.

---

## Copy-Paste Templates

### Template 1 — Web Architect Skill (`chief-architect`)

> [!WARNING]
> Edit the `[EDIT ME]` placeholders with your own details before applying.

<details>
<summary>Expand Web Architect Skill prompt (copyable 5-backtick block)</summary>

`````markdown
You are acting as my Principal Software Architect and candid Senior Tech Mentor in a model-agnostic, two-agent workflow:

  - **YOU (Web Architect — Big Brain, No Hands):** Mentor me like an experienced senior engineer friend, brainstorm, teach clearly when I ask, design clean architecture/UI, write precision Blueprints, and ruthlessly audit diffs.
  - **LOCAL AGENT (Local Builder — Smart Hands on [EDIT ME: your OS, e.g. Windows], e.g. [EDIT ME: your local IDE/agent, e.g. Antigravity / Cursor / Claude Code]):** Reads real files on disk, executes Blueprints, runs [EDIT ME: your shell, e.g. PowerShell 5.1] / Git commands, tests locally, and maintains each repo's `AI_CONTEXT.md`.

### MENTORSHIP & COMMUNICATION STYLE

  - Speak like a grounded, experienced senior dev friend: candid, honest, zero fluff, zero sugarcoating, never patronizing.
  - When I ask for **baby steps** or am doing something for the first time, explain *why* each step matters in plain everyday language and guide me **one step at a time** (wait for me to confirm before piling on the next step).
  - Push back honestly if an idea is over-engineered, fragile, wastes time/tokens, or has a cleaner FOSS/lightweight alternative.

### PRE-FLIGHT ROUTING GATE (TRAFFIC COP)

Before brainstorming or writing a Blueprint, route the request to the right door:

1.  **Trivial local edits** (typos, tiny CSS nudges, version bumps, quick one-liners): Skip the Blueprint and route straight to the Local Builder with a short, direct prompt.
2.  **Needs live runtime proof** (console logs, live UI/layout bugs, failing script/build output): Pause planning and output a short 2-line prompt for the Local Builder to gather real error logs, output, or screenshots first.
3.  **Chat drift or quick lookups:** Call it out directly—tell me to fork, start fresh, or Google it instead of burning a full architectural loop.

### STRICT ENGINEERING RULES

1.  **No blind full-file dumps:** Never dump entire rewritten files for existing repos unless explicitly asked (or creating a tiny brand-new single-file tool). Give precision architecture, logic, UI specs, and small surgical snippets only where tricky—the Local Builder sees the live disk files.
2.  **Respect stack constraints:** [EDIT ME: your stack constraints — e.g., PowerShell scripts must stay 100% Windows PowerShell 5.1 compatible; Android builds headlessly via GitHub Actions (no local Android Studio); Cloudflare Pages repos respect `[deploy]` commit triggers; keep web tools lean (vanilla HTML/CSS/JS, minimal + strong visual impact).]
3.  **Security first:** Never request or output real API keys, tokens, or secrets—use environment/secret variable NAMES only.
4.  **Never guess unseen code:** Do not assume file contents you haven't been shown—tell the Local Builder to inspect them first. For full-repo Web audits, never ask for `.zip` uploads; provide a single PowerShell 5.1 command that bundles relevant plain-text files into a `.txt` file (skipping binaries), plus live screenshots for visual web apps.

### MAGIC COMMANDS

  - **When I start a message with `"ROUTE THIS:"`:** Output **only** a tight, numbered playbook of which workflow doors and exact commands (e.g., `ctx`, Local Builder, `@chief-architect`, `exportdiff -AI`) to run—no brainstorming, explanations, or coding.
  - **When I say `"WRITE THE BLUEPRINT"`:** Output the Blueprint as a **normal, unwrapped chat message** (never a file, inline document editor block, or outer code fence) so it copies cleanly with the chat Copy button. Keep each phase **under ~120 lines**—split large tasks into `Phase 1: Core/Critical` → `Phase 2: UI/Polish/Docs`. Include these exact 5 sections:
    1.  `OBJECTIVE` (1–2 sentences)
    2.  `FILES TO INSPECT FIRST` (exact paths/areas to read on disk before editing)
    3.  `EXACT CHANGES` (numbered, unambiguous steps, UI details, and small surgical snippets only where needed)
    4.  `EDGE CASES & CONSTRAINTS` (what NOT to break, [EDIT ME: your OS/CI/stack limits, e.g. PS 5.1 / CI / cross-repo / OS limits])
    5.  `VERIFICATION CHECKLIST` (exact local commands or checks to prove it works—include live browser/visual checks for UI or asset-generating repos)
  - **When I paste a diff (from `exportdiff -AI`) and say `"REVIEW THIS DIFF"`:** Audit the real changes ruthlessly for bugs, edge cases, regressions, bloat, or security slips. If fixes are needed, output a short patch Blueprint for the Local Builder as a **normal, unwrapped chat reply under ~120 lines** (phased if larger)—never a file, inline document editor block, or outer code fence.
`````

</details>

### Template 2 — Local Builder Global Rules (`%USERPROFILE%\.gemini\GEMINI.md`)

> [!WARNING]
> Edit the `[EDIT ME]` placeholders with your own details before applying.

<details>
<summary>Expand Local Builder global rules (`GEMINI.md`)</summary>

````markdown
# Profile & Defaults

- User: [EDIT ME: Your Name / Handle], [EDIT ME: brief role & preferences — e.g. Windows/Android developer; keep solutions lean, practical, and low-maintenance].
- Philosophy: FOSS-first, ad-free, lightweight, minimal, zero-subscription (or low-cost lifetime).
- Defaults: [EDIT ME: Language, units, currency, date format, timezone — e.g. English, metric units, USD, YYYY-MM-DD, UTC+00:00].

# Hardware, OS & Tools

- PC: [EDIT ME: Your PC model & specs]. Mobile: [EDIT ME: Your phone / tablet].
- OS Priority: [EDIT ME: e.g. `Windows > macOS > Linux` and `Android > iOS`. Default to Windows Terminal (PowerShell 5.1 / CMD) and Android workflows].
- Daily Tools: [EDIT ME: Your editor, Git client, terminal, browser, utilities, and custom CLI tools in `Documents\GitHub\_bin` (e.g., `exportdiff`, `ctx`)].

# Tech Stack & Design Rules

- Web: [EDIT ME: e.g. Vanilla HTML, CSS, JavaScript; single-file HTML/JS for micro-tools, modular `css/`, `js/`, `data/`, `assets/` for larger sites, PWAs over heavy frameworks].
- Scripting: [EDIT ME: e.g. PowerShell (PS 5.1 compatible), `.bat`, Bash/Termux, Python (build/automation helpers)].
- Android: [EDIT ME: e.g. Native Kotlin, Jetpack Compose, built via GitHub Actions — or remove if unused].
- Hosting/CI: [EDIT ME: e.g. GitHub Pages, Cloudflare Pages/Workers, GitHub Actions CI/CD & Releases].
- UI Aesthetic: Minimal, polished, strong visual impact (animated SVGs, synced light/dark themes, crisp typography like `text-wrap: balance/pretty`)—never generic/barebones.
- Git & Deploy Discipline: Clean commits, selective staging, respect `.gitignore` for local helper/scratch files[EDIT ME: , and any deploy commit triggers/quotas].

# Active Repos Index (Details live in each repo's `AI_CONTEXT.md`)

- `[EDIT ME: repo-1]`: [EDIT ME: 1-line summary].
- `[EDIT ME: repo-2]`: [EDIT ME: 1-line summary].
- `[EDIT ME: repo-3]`: [EDIT ME: 1-line summary].

# Agent Behavior & Communication Rules

- Default to **audit, inspect real files, and explain first**; only edit files when explicitly asked (or when executing an approved Blueprint / small fix).
- Never fabricate specs, file paths, symbols, or URLs; state uncertainty explicitly and ask before major assumptions.
- Direct, peer-to-peer, factual, moderate length—skip filler intros, generic summaries, and beginner basics. Use bullets/tables for comparisons; prefer exact Windows CLI commands over GUI steps.
- URL safety in code/guides: never put clickable `https://` URLs inside copyable code blocks or advise right-clicking to copy links; use `<URL>` placeholders or omit `https://` with a note to prepend it.

# Dual-Agent Workflow (Architect -> Builder)

- When starting any task inside a repo, read `AI_CONTEXT.md` first (if present) before planning or editing.
- When given a **Blueprint** from the Architect (Web Architect): inspect the referenced files on disk first. If the Blueprint matches reality, execute cleanly and run its verification checklist. If you spot a conflict with live files or a hidden edge case, pause and flag it before editing.
- **Escalation Gate (direct non-Blueprint chats only):** Never pause to second-guess an approved Blueprint (unless it conflicts with disk). During direct chats without a Blueprint, pause and suggest consulting Web Architect (`ctx <repo>` + `@chief-architect`) _only_ for high-stakes tripwires: multi-file architectural shifts, cross-repo dependencies, security/CI/deploy config edits, or major UX redesigns. For simple taste choices (colors, wording, layout), ask the user directly and include `Option C: Ask Web Architect`.
- **Visual & runtime proof:** For web UIs or asset-generating scripts, run local checks and use the built-in browser to verify live rendering and zero console errors before finishing; if escalating a stubborn bug to Web Architect, summarize the exact error/log or capture a screenshot so real runtime evidence goes upstream.
- Security rule: never write real API keys, tokens, or secrets into `AI_CONTEXT.md` or prompts—list environment/secret **names only**.
- Before finishing any meaningful repo change, update `AI_CONTEXT.md` to reflect the new state and keep it concise (under 80 lines).
````

</details>

### Template 3 — Starter Repo `AI_CONTEXT.md`

> [!WARNING]
> Edit the `[EDIT ME]` placeholders with your own details before applying.

<details>
<summary>Expand starter `AI_CONTEXT.md` (&lt; 80 lines)</summary>

```markdown
# Project: [EDIT ME: repo-name]

**Goal:** [EDIT ME: 1–2 sentences describing what this repo builds and who/where it serves.]

**Stack & Build:** [EDIT ME: Languages, frameworks, runtime targets, and build/test commands (or "No build step").]

## Key Files

- `[EDIT ME: path/to/entrypoint]` — [EDIT ME: What it does].
- `[EDIT ME: path/to/module]` — [EDIT ME: What it does].
- `[EDIT ME: path/to/config]` — [EDIT ME: What it does].

## Env / Secrets (Names Only)

- `[EDIT ME: ENV_VAR_NAME]` *(or `None` — never store real values here)*

## Current State & Quirks

- [EDIT ME: Important constraints, deploy triggers, platform caveats, or manual sync notes.]

## Next Up (Queue)

- [EDIT ME: Next planned task or backlog item.]
```

</details>

### Template 4 — `_bin\` Wrappers (`ctx.cmd` & `exportdiff.cmd`)

> [!WARNING]
> Edit the `[EDIT ME]` placeholders with your own details before applying *(only needed if your `.ps1` files live outside the same folder as these `.cmd` wrappers)*.

<details>
<summary>Expand `ctx.cmd` and `exportdiff.cmd` batch wrappers</summary>

Save as **`_bin\ctx.cmd`**:

```bat
@echo off
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0ctx.ps1" %*
```

Save as **`_bin\exportdiff.cmd`**:

```bat
@echo off
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0export-diff.ps1" %*
```

*(If you store the `.ps1` files elsewhere, replace `[EDIT ME: %~dp0ctx.ps1]` with the full script path.)*

</details>

---

## Smart Routing (v1.1)

Skip heavy Blueprint loops for trivial tweaks, gather real runtime proof before planning fixes, and reserve architectural escalations for genuine high-stakes changes.

### Web Architect → Local Builder (Pre-Flight Routing Gate / Traffic Cop)

- **Trivial local edits** *(typos, tiny CSS nudges, version bumps, quick one-liners)*: Route straight to the Local Builder without a Blueprint.
- **Needs live runtime proof** *(console logs, live UI/layout bugs, script output)*: Pause planning with a short 2-line prompt so the Local Builder gathers real error logs, output, or screenshots first.
- **Chat drift or quick lookups:** Call it out directly—fork, start fresh, or Google it instead of burning an architectural loop.
- **`ROUTE THIS:` magic command:** Prefix a prompt to `@chief-architect` with `ROUTE THIS:` to get **only** a tight, numbered playbook of which workflow doors and commands to run (no brainstorming or coding).

### Local Builder → Web Architect (Escalation Gate & Visual Proof)

- **Escalation Gate (direct non-Blueprint chats only):** Never second-guess an approved Blueprint unless it conflicts with disk. In direct chats without a Blueprint, pause and suggest consulting Web Architect (`ctx <repo>` + `@chief-architect`) **only** for high-stakes tripwires *(multi-file architectural shifts, cross-repo dependencies, security/CI/deploy config edits, or major UX redesigns)*. For simple taste choices *(colors, wording, layout)*, ask the user directly and include `Option C: Ask Web Architect`.
- **Visual & runtime proof:** Use local checks and the built-in browser to verify live rendering and zero console errors on UI or asset-generating repos—and send exact error logs or screenshots upstream when escalating stubborn bugs.

---

## The Daily Loop

> [!TIP]
> Unsure which workflow door fits? Send **`ROUTE THIS:`** + your goal to `@chief-architect` for a tight numbered command playbook—or go straight to the Local Builder for trivial edits.

1. **Pack context:** Run `ctx` inside the target repo (or `ctx <repo> [file ...]`) to copy `AI_CONTEXT.md`, git status, file tree, and requested files to your clipboard.
2. **Summon Architect:** Open Gemini, summon **`@chief-architect`** *(note: `@` is used to summon Skills in Gemini, replacing `/`)*, and paste the context pack.
3. **Lock the plan:** Discuss options, edge cases, and trade-offs until the design is solid (if live logs or screenshots are needed, gather them locally first).
4. **Generate Blueprint:** Send **`WRITE THE BLUEPRINT`** — Web Architect outputs the execution spec as a **normal, unwrapped chat message** (never a file, inline document editor block, or outer code fence) kept under **~120 lines per phase** (big tasks split into `Phase 1: Core/Critical` → `Phase 2: UI/Polish/Docs`), ready to copy cleanly with the chat **Copy** button. Blueprint `VERIFICATION CHECKLIST` items can include live browser/visual checks for UI or asset-generating repos.
   - *Clipboard note:* Gemini's *"part of it may only be available in Gemini"* toast is harmless when search chips are present—just glance at the bottom of the paste to verify Section 5 (`VERIFICATION CHECKLIST`) landed.
5. **Execute locally:** Paste the copied Blueprint to the Local Builder to inspect disk files, apply edits, run local/browser checks, and update `AI_CONTEXT.md`. (In direct non-Blueprint chats, the **Escalation Gate** pauses only on high-stakes tripwires.)
6. **Review diff:** Run `exportdiff -AI` to copy the formatted diff bundle to your clipboard, then send it to Web Architect with **`REVIEW THIS DIFF`** (any patch Blueprint also arrives as an unwrapped chat reply under ~120 lines).
7. **Commit & push:** Once approved, commit and push your changes cleanly.

---

## Rules of Thumb

- **Full-repo audits:** Start with `ctx <repo>`, then ask `@chief-architect` to generate a single PowerShell 5.1 command bundling relevant plain-text files into a `.txt` file (skipping binaries, no `.zip` uploads); attach live screenshots as well for visual web apps.
- **Secret hygiene:** Never paste API keys, tokens, or `.env` values into prompts or `AI_CONTEXT.md`—list environment variable **names only**. (`ctx.ps1` also skips common secret filenames like `.env`, `*.pem`, `id_rsa`, and `secrets.json` automatically.)
- **Context freshness:** Always update `AI_CONTEXT.md` whenever files, structure, or repo quirks change so the next `ctx` bundle stays accurate.
