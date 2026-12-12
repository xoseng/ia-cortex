# ia-cortex manual (v3.0.0)

🇪🇸 [Leer en castellano](MANUAL.es.md) · [README](../README.md)

This manual is never loaded into an AI session (it costs 0 tokens). Open it
with `<cortex>/scripts/manual.sh` (glow or less), `manual.sh --web` (GitHub)
or `/ia-cortex manual`.

## Contents
1. [Concepts](#1-concepts)
2. [Install, update, uninstall](#2-install-update-uninstall)
3. [The `/ia-cortex` command](#3-the-ia-cortex-command)
4. [Scripts](#4-scripts)
5. [Typical workflows](#5-typical-workflows)
6. [Agents](#6-agents)
7. [Configuration](#7-configuration)
8. [`check` warnings and how to fix them](#8-check-warnings-and-how-to-fix-them)
9. [Security](#9-security)

---

## 1. Concepts

ia-cortex is a folder of Markdown files (the **cortex**) that Claude Code and
OpenCode read. It is **rules**, not a program: short, clear rules so that the
AI reasons by itself. Everything is optional and proportional: working without
projects or agents is the normal case.

```
ia-cortex/
├── INSTRUCTIONS.md   ← always loaded: base rules (updated with each version)
├── MY-RULES.md       ← always loaded: YOUR rules about the cortex (never touched)
├── INDEX.md          ← always loaded: one line per area
├── GUIDE.md          ← read only when writing
├── topics/           ← general knowledge
├── projects/         ← what only matters in one project
├── agents/           ← your agent catalog
├── backup-configs/   ← dated config backups
└── scripts/          ← scripts, the /ia-cortex command, flows, agent templates, manual
```

### Topics, projects and agents
| Part | What goes there | Example |
|---|---|---|
| `topics/` | General knowledge, useful outside any project | NAS address and shares; how to restart the ERP |
| `projects/<name>/` | What only matters in one project | JS patch for AM/PM in the ERP clock-in module |
| `agents/` | Agent catalog (one file per agent) | `reviewer-erp.md` |

**What goes where:** when storing, the AI classifies **each fact** (not the
whole session) with one question: *"would it help outside this project?"*
Yes → topic; no → project. It proposes everything together, one line per fact
with its destination; you confirm or move. If in doubt, it asks.

- **Each fact lives in one place.** Projects and topics link to each other:
  the project has `Related topics: topics/erp/INDEX.md` and the topic has
  `Related projects: projects/erp-clock-in/`. They are read only when needed.
- A fact moves from a project to a topic only if it is clearly general, and
  with your OK.
- **Archived projects** (`status: archived`) are not loaded and not listed.

### Indexes by levels
`INDEX.md` (loaded) → the INDEX.md of an area, project or the catalog → the
note. No index over 40 entries (from 30 the AI proposes grouping); at most 2
folder levels under `topics/` and inside a project. Every note starts with:
```
---
updated: 2026-12-12
status: verified        # verified | pending | obsolete
---
```
A project's INDEX.md uses `status: active | archived`.

### What is loaded
Only `INSTRUCTIONS.md`, `MY-RULES.md` and `INDEX.md`: about 600 tokens per
session, whether you have 10 notes or 600. `check.sh` estimates it; `/context`
in Claude Code gives the exact figure. Inside a project, its INDEX.md is loaded
too (through the project's `CLAUDE.md`).

### Content language
The AI **stores** content in English by default (`CONTENT_LANG=en`) and always
**replies** in your language. English uses fewer tokens and anyone can read it.

## 2. Install, update, uninstall

```bash
git clone https://github.com/xoseng/ia-cortex.git && cd ia-cortex
./install.sh            # or --lang es; --dry-run shows the plan only
```
The installer shows a **plan** and changes nothing until you say yes. It never
uses `sudo` and backs up every config file before touching it. It adds a block
between `<!-- ia-cortex:inicio -->` and `<!-- ia-cortex:fin -->` to
`~/.claude/CLAUDE.md`, the cortex files to `"instructions"` in
`~/.config/opencode/opencode.json`, and the `/ia-cortex` command to both.

**Update:** `/ia-cortex version` shows the installed and the latest published
version (without downloading). `/ia-cortex update`, or in a terminal:
```bash
<cortex>/scripts/update.sh update
```
It downloads only the latest **tag** (never `main`) into a temporary folder,
shows *from → to* and the CHANGELOG, runs the new `install.sh` (with its plan
and OK) and deletes the temporary folder even if something fails.

**Coming from 2.x:** the installer creates the empty `projects/` and `agents/`
folders. Your notes, `INDEX.md` and `MY-RULES.md` are not touched.

**Uninstall:** `<cortex>/scripts/uninstall.sh`. It removes only what ia-cortex
added (with backups), including the global agents it generated. It warns about
uncommitted or unpushed work. **The cortex folder is never deleted.**

## 3. The `/ia-cortex` command

Type it in Claude Code or OpenCode. Spanish words work too (in brackets). You
can also just ask in your own words. **Nothing changes until you see the
change and say OK.**

| Command | What it does |
|---|---|
| `/ia-cortex` / `help` (ayuda) | Short help |
| `/ia-cortex manual` | How to open this manual |
| **Topics** (temas) | |
| `topics [area]` | Tree of areas and notes, with status and date (read only) |
| `topics show homelab/nas` (ver) | Show a note (by path or number) |
| `topics add <text>` (añadir) | Store something; the AI proposes the destination |
| `topics add homelab/nas <text>` | Store it straight into that note or area (`homelab/`) |
| `topics edit 3 <change>` (editar) | Edit a note (before/after) |
| `topics mv 3 study` (mover) | Move a note or area (`git mv`, indexes updated) |
| `topics rm 3` (borrar) | Delete a note (recoverable with git) |
| **Projects** (proyectos) | |
| `init project [name]` (iniciar proyecto) | Start a project, question by question |
| `projects` | Active projects (read only) |
| `projects show shop` (ver) | Show a project's INDEX.md |
| `projects archive shop` (archivar) / `unarchive` | Archive or bring back a project |
| `projects archived` (archivados) | List archived projects |
| **Agents** (agentes) | |
| `agents list` | Catalog, base templates and installed agents |
| `agents add reviewer-erp` | New agent from a template or another agent |
| `agents install reviewer-erp` | Install it in the current project (`--global` if you ask) |
| `agents rm reviewer-erp` | Remove the generated copies and/or the agent |
| **Rules** (normas) | |
| `rules` | All rules, numbered (M = MY-RULES.md, G = CLAUDE.md), flags clashes |
| `rules add <text>` | Add a rule (MY-RULES.md; `--pc` = this machine only) |
| `rules edit M2 <change>` / `rules rm G3` | Edit / delete a rule |
| **Other** | |
| `sync` | Sync with GitHub; helps with conflicts |
| `check` | Health check, explained |
| `repair` (reparar) | Fix orphan notes, missing index lines and broken references |
| `export <topic\|project>` (exportar) | Package something to share it |
| `import <path>` (importar) | Bring in a package someone exported |
| `version` / `update` (actualizar) | See / install the latest version |

## 4. Scripts

All in `<cortex>/scripts/`, all accept `--lang es|en`. None changes anything
without showing a plan and waiting for OK.

| Script | Use |
|---|---|
| `install.sh [--dry-run]` | Install, reinstall, migrate (also after `update`) |
| `uninstall.sh [--dry-run]` | Disconnect ia-cortex (keeps the cortex) |
| `check.sh [cortex]` | Health check. Read only, no network. Exit 1 on errors |
| `sync.sh [cortex]` | Commit (with OK), `pull --rebase`, `push` |
| `update.sh version\|update` | Latest version / update from its tag |
| `agents.sh list\|check\|install\|rm` | Agents (section 6) |
| `scan.sh <folder>` | Secrets and sensitive data before sharing. Read only |
| `manual.sh [--web]` | This manual |

## 5. Typical workflows

**Daily:** `/ia-cortex sync` when you start and when you finish on each
machine. Ask normally; the AI looks things up in the cortex and offers to
store what it learns.

**Start a project:** open Claude Code in the parent folder and type
`/ia-cortex init project`. The AI asks one question at a time, each with a
proposal: name and path (default `<current folder>/<name>`), what it is,
related topics, type, production, stack and tests, agents (proportional:
small → none; medium → implementer + reviewer; large or production → + tester;
with model and effort), template for each agent, own rules. Then it shows a
summary and waits for OK. It creates `projects/<name>/INDEX.md`, a
`CLAUDE.md` in the project folder that points **only** to that INDEX.md (and
an `AGENTS.md` if you use OpenCode), and installs the chosen agents in the
project. You can also give all the answers at once or create it by hand.

**Share with a colleague:** `/ia-cortex export projects/shop`. The AI
proposes what to take (notes, related topics, agents), runs `scan.sh`, warns
about internal IPs, paths or names, and creates a folder (or zip) with an
`IMPORT.md`. Your colleague runs `/ia-cortex import <path>`: version check,
plan with clashes (merge / rename / skip), import with OK, then `repair`.
Each person has their own cortex; `repair` fixes the references.

**Another machine:** clone your private cortex repo and run
`scripts/install.sh` from it.

**Update:** `/ia-cortex version`, then `! <cortex>/scripts/update.sh update`.

## 6. Agents

Agents are Markdown files: edit them by hand or ask "make another one from
this one". No project is needed.

- **Base templates** (`scripts/agent-templates/`, updated with each version,
  do not edit): `implementer`, `reviewer` (read only), `tester` (only test
  files) and `orchestrator`.
- **The orchestrator is the main session:** it talks to you, plans, hands out
  tasks and checks results. Subagents do not talk to you, do not launch other
  agents and never write to the cortex: they report "To store" items and the
  orchestrator proposes them to you.
- **Catalog:** `agents/<name>.md` (one line each in `agents/INDEX.md`). For
  one project only: `projects/<name>/agents/`.
- **Installed where they are used:** `agents.sh install <name> --project
  <folder>` writes `.claude/agents/<name>.md` and `.opencode/agents/<name>.md`
  in that project. `--global` writes to `~/.claude/agents/` and
  `~/.config/opencode/agents/`, but Claude then loads the description of every
  global agent in every session. It only writes agent files, never any setting.
- In Claude the orchestrator is not generated: the project INDEX.md says
  "Orchestrator: follow `<its file>`". In OpenCode it is a `primary` agent.
- Generated files carry a marker `<!-- ia-cortex:agent v… -->`: your own
  agents are never overwritten or removed. Edit the cortex file, then
  install again.

Neutral file (every value in double quotes):
```
---
name: "reviewer-erp"
description: "Reviews ERP changes for bugs and rule breaks. Read-only."
role: "subagent"                 # subagent | primary
base: "reviewer"
claude-model: "sonnet"           # sonnet | opus | haiku | fable | inherit | claude-...
claude-effort: "medium"          # low | medium | high | xhigh | max
claude-tools: "Read, Grep, Glob, Bash"
opencode-model: "anthropic/claude-sonnet-5-5#high"
opencode-edit: "deny"            # allow | ask | deny
opencode-shell: "ask"
opencode-shell-allow: "git diff*, git log*"
---
Instructions of the agent...
```
(The `#` comments above are explanations only: real files carry no comments.)
Empty value = the AI's default. `agents.sh check` and `check.sh` validate it.

## 7. Configuration

`~/.config/ia-cortex/config` (per machine, created by the installer):

| Key | Default | Meaning |
|---|---|---|
| `CORTEX_DIR` | `~/ia-cortex` | Cortex path |
| `VERSION` | — | Installed version |
| `CONTENT_LANG` | `en` | Language of stored content (and of the CLAUDE.md block title) |
| `RULES_TARGET` | `my-rules` | Where `rules add` writes: `my-rules` or `claude` |
| `BACKUP_MAX_MB` | `50` | Size limit of `backup-configs/` |
| `SYNC_BACKUPS` | `no` | Whether `backup-configs/` goes to git |
| `REPO_URL` | the official repo | Where `update` looks for tags |

After changing `CONTENT_LANG`, run `install.sh` again.

## 8. `check` warnings and how to fix them

✗ = error (exit code 1), ! = warning. "Installer" = `scripts/install.sh`.

| Message | Fix |
|---|---|
| ✗ config does not exist / has no CORTEX_DIR | Run the installer |
| ✗ cortex folder does not exist | It was moved or deleted: restore it or run the installer with the new path |
| ✗ Missing INSTRUCTIONS.md, GUIDE.md… / folder topics/ | Run the installer (it recreates them; notes are kept) |
| ! Missing folder projects/ or agents/ | Run the installer (creates them empty) |
| ✗ Old Spanish name | Run the installer: it migrates with `git mv` |
| ! Installed version / INSTRUCTIONS.md / GUIDE.md from another version | Run the installer of the version you want |
| ! CONTENT_LANG does not match INSTRUCTIONS.md | Run the installer to apply it |
| ! RULES_TARGET is not valid | Set `my-rules` or `claude` in the config |
| ✗ CLAUDE.md missing / has no ia-cortex block / points to another path | Run the installer |
| ✗ Broken markers | Fix the `<!-- ia-cortex:inicio/fin -->` lines by hand, then run the installer |
| ✗ opencode.json missing / invalid / without the cortex paths | Run the installer; with `opencode.jsonc` add the paths by hand |
| ! /ia-cortex command missing / from another version / not from ia-cortex | Run the installer (a foreign file is never overwritten) |
| ✗ index over 40 entries · ! over 30 | Group into areas or sub-areas (`topics mv`) |
| ✗ index links to something that does not exist | `/ia-cortex repair` |
| ✗ Folder without INDEX.md · ✗ Missing projects/INDEX.md | `/ia-cortex repair` |
| ! INDEX.md not linked from the index above / from INDEX.md | `/ia-cortex repair` |
| ! File with no entry in any index | `/ia-cortex repair` |
| ! Broken reference in X: Y | `/ia-cortex repair` (remove it, keep it or re-point it) |
| ! More than N folder levels | Flatten with `topics mv` |
| ! files with spaces or capitals | Rename to lowercase-with-hyphens (`topics mv`) |
| ! Note without header / invalid status | `topics edit` adds or fixes it |
| ! Note marked obsolete | Delete it (`topics rm`) or update it |
| ! project: no header / invalid status / active in ARCHIVED.md / archived in INDEX.md | `projects archive` or `unarchive`, or fix its header |
| ✗ Agent: … | Fix the agent's header (see section 6), then `agents.sh check` |
| ! agent generated from a file that no longer exists | `agents.sh rm <name> --global` |
| ! fixed load over 2000 tokens | Shorten MY-RULES.md or the root index |
| ! not using git / no remote / no upstream | Run the installer and enable git; `git push -u origin main` |
| ! uncommitted changes / commits not pushed / not pulled | `/ia-cortex sync` |
| ✗/! pre-push hook missing, not executable, foreign or old | Run the installer and answer yes to git |
| ✗ core.hooksPath set | Remove it (`git config --unset core.hooksPath`) or call the hook from your hooks |
| ! gitleaks not installed | Optional: install gitleaks for a thorough check |
| ✗ backup-configs/ in git although you chose not to push it | Run the installer |
| ! backup-configs/ over the limit | Raise `BACKUP_MAX_MB` |

## 9. Security

- Every push is checked for secrets by `.git/hooks/pre-push` (gitleaks if
  installed, otherwise basic patterns). If the remote commit is not on this
  machine it checks the whole history. False positive: `git push --no-verify`.
- `backup-configs/` stays local unless you choose otherwise.
- Never stored or copied: passwords, tokens, keys, `~/.claude/.credentials.json`,
  `~/.claude.json`, SSH keys, conversations.
- Before sharing anything: `scan.sh` (export does it for you).
- Company data (internal IPs, servers): check your company's policy before
  syncing them to a personal account or sharing them.
