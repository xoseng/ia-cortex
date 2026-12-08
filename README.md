# ia-cortex

**Shared, local Markdown memory for your AI coding agents (Claude Code and OpenCode).**

🇪🇸 [Leer en castellano](README.es.md)

Your agent forgets everything between sessions. ia-cortex gives it a memory
that you own: plain Markdown files in a folder on your disk, optionally synced
with a private Git repo. The agent looks things up before asking you, proposes
storing what it learns, and never writes anything without your OK.

- **Yours and portable:** plain Markdown, no database, no service. Read and edit
  it by hand. Works with any agent that can read files.
- **Cheap in tokens:** about **570 tokens** loaded per session, whether you have
  10 notes or 600. Details are read only when needed.
- **Safe by design:** shows a plan and waits for your OK, backs up every config
  file before touching it, never uses `sudo`, blocks pushes that contain secrets.
- **Built for years:** notes grouped in areas with their own index, a health
  check (`check.sh`), versioned updates and multi-machine sync.

---

## Contents
1. [How it works](#how-it-works)
2. [Requirements](#requirements)
3. [Install](#install)
4. [Daily use: the `/ia-cortex` command](#daily-use-the-ia-cortex-command)
5. [Content language](#content-language)
6. [Several machines](#several-machines)
7. [Security](#security)
8. [Configuration](#configuration)
9. [Updating (and coming from v1)](#updating-and-coming-from-v1)
10. [Uninstall](#uninstall)
11. [Limitations and FAQ](#limitations-and-faq)
12. [License](#license)

---

## How it works

Two levels: what the agent **always** loads is tiny; everything else is read
**on demand**.

```
ia-cortex/
├── INSTRUCTIONS.md   ← always loaded: how to use the cortex (short, English)
├── MY-RULES.md       ← always loaded: YOUR rules about the cortex (synced)
├── INDEX.md          ← always loaded: one line per AREA
├── GUIDE.md          ← read only when writing: format and organization rules
├── topics/           ← your notes, grouped in areas
│   ├── homelab/
│   │   ├── INDEX.md  ← one line per note in this area
│   │   ├── nas.md
│   │   └── router.md
│   ├── study/
│   │   ├── INDEX.md
│   │   └── kubernetes/ ← sub-area (2 levels max)
│   └── media-server.md ← a standalone note
├── backup-configs/   ← dated backups of your agent configs
└── scripts/          ← install.sh, uninstall.sh, check.sh, sync.sh, ia-cortex.md
```

**Looking something up:** `INDEX.md` (loaded) → the area's `INDEX.md` → the note.
If the indexes are not enough, the agent searches `topics/` by keyword.

**Why it scales:** the 40-entry limit is **per index**, not per cortex. The root
index lists areas, so 40 areas × 40 notes = 1,600 notes with small indexes (more
with sub-areas). The per-session cost does not grow with the number of notes.

**Every note starts with a small header:**
```
---
updated: 2026-12-07
status: verified        # verified | pending | obsolete
---
```
The agent updates it when editing; it does not use `obsolete` notes and offers
to delete them; `/ia-cortex topics` flags notes not reviewed in 6 months. When a
fact changes, the agent fixes the old line instead of piling up "now it is…":
the old value stays in Git history.

## Requirements

- **Linux** with `bash` 4+ (developed and tested on Arch Linux; uses GNU tools).
- **Claude Code** and/or **OpenCode**.
- `git` (recommended: history, sync, secrets hook).
- `jq` (recommended: needed to edit `opencode.json` automatically).
- Optional: `gh` (to create the private GitHub repo), `gitleaks` (thorough
  secrets check). On Arch: `sudo pacman -S git jq github-cli gitleaks`.

## Install

```bash
git clone https://github.com/xoseng/ia-cortex.git
cd ia-cortex
./install.sh            # or: ./install.sh --lang es
./install.sh --dry-run  # only show the plan, change nothing
```

The installer asks for the cortex path (default `~/ia-cortex`), shows a
**plan**, and does nothing until you answer yes. Then it:

1. Creates the cortex structure (never overwrites your notes).
2. Backs up your current Claude/OpenCode config to `backup-configs/`.
3. Adds a block to `~/.claude/CLAUDE.md` (between `<!-- ia-cortex:inicio -->`
   and `<!-- ia-cortex:fin -->`) that imports `INSTRUCTIONS.md`, `MY-RULES.md`
   and `INDEX.md`; the rest of the file is untouched.
4. Adds the same three files to `"instructions"` in
   `~/.config/opencode/opencode.json` (with `opencode.jsonc` or without `jq` it
   tells you the lines to add by hand).
5. Installs the `/ia-cortex` command for both agents and copies the scripts to
   `scripts/` inside the cortex.
6. Optionally: Git with a secrets pre-push hook, and a **private** GitHub repo.

**Check it worked:** in Claude Code run `/context` (you should see the three
files under *Memory files*) and `/ia-cortex help`. Or run `scripts/check.sh`.

> **Where do my rules go?**
> - `~/.claude/CLAUDE.md`: general rules **for this machine** (hardware, how you
>   like to work…). Not synced.
> - `MY-RULES.md`: rules **about the cortex**, on **all** your machines (synced).

## Daily use: the `/ia-cortex` command

| Command | What it does |
|---|---|
| `/ia-cortex` or `/ia-cortex help` | Fixed help text (no tokens wasted) |
| `/ia-cortex topics` | Tree of areas and notes with status and date (read only) |
| `/ia-cortex topics homelab` | One area only |
| `/ia-cortex topics show homelab/nas` | Show a note (by path or by its number) |
| `/ia-cortex topics add <text>` | Store something new (suggests the area) |
| `/ia-cortex topics add homelab/nas <text>` | Store it straight into that area/note |
| `/ia-cortex topics edit 3 <change>` | Edit a note (before/after, waits for OK) |
| `/ia-cortex topics mv 3 study` | Move a note or area (`git mv`, updates indexes) |
| `/ia-cortex topics rm 3` | Delete a note (recoverable from Git) |
| `/ia-cortex rules` | All rules, numbered (M = MY-RULES.md, G = CLAUDE.md), flags clashes |
| `/ia-cortex rules add <text>` | Add a rule (MY-RULES.md by default; `--pc` = this machine only) |
| `/ia-cortex rules edit M2 <change>` / `rules rm G3` | Edit / delete a rule |
| `/ia-cortex sync` | Sync with GitHub; helps you solve conflicts |
| `/ia-cortex check` | Health check, explained |

Spanish aliases work too: `temas`, `normas`, `ver`, `guardar`, `editar`, `borrar`.

**You don't need the command.** "What do I have about the NAS?", "add the
backup schedule to the NAS note", "what rules do I have?" — the agent follows the same
flow. Nothing is written until it shows you the change and you say OK.

## Content language

Everything the agent **stores** (notes, index lines, `MY-RULES.md`) is written in
**English by default**, even if you talk to it in another language. It always
**replies** in your language. Why: English uses fewer tokens (one published test
measured the same passage at about 45 % more tokens in Spanish on Claude), and
anyone can read your notes.

To store content in another language, set `CONTENT_LANG` in
`~/.config/ia-cortex/config` (e.g. `CONTENT_LANG=es`) and run `install.sh`
again. `check.sh` warns if the setting and `INSTRUCTIONS.md` disagree.

## Several machines

1. On the first machine: enable Git and create the private repo during install.
2. On another machine: clone **your private repo** to the same path (or any
   path) and run `scripts/install.sh` from it.
3. Run **`/ia-cortex sync`** (or `scripts/sync.sh`) **when you start and when you
   finish** working. It commits pending changes (asking first), pulls with
   `rebase`, and pushes.

On a **conflict** (the same file changed on two machines) it **stops** and
changes nothing else. `/ia-cortex sync` shows you both versions, proposes a
merge and waits for OK; or undo with `git -C <cortex> rebase --abort`.

`~/.claude/CLAUDE.md` is per machine and is not synced.

## Security

- **Secrets hook:** every push (yours or the agent's) is checked by
  `.git/hooks/pre-push`. With `gitleaks` installed it uses it; otherwise a basic
  pattern check (private keys, GitHub/Anthropic/AWS tokens, `password=…`). It
  blocks the push if it finds something. It is **not a guarantee**. False
  positive: `git push --no-verify`.
- **Backups stay local by default:** `backup-configs/` is not pushed unless you
  choose so (configs may hold keys).
- **Never copied:** `~/.claude/.credentials.json`, `~/.claude.json`,
  conversations, SSH keys, credential files.
- The GitHub repo is always created **private**.
- **Company data:** internal IPs and server details are sensitive. Check your
  company's policy before syncing them to a personal account.

## Configuration

`~/.config/ia-cortex/config` (created by the installer):

| Key | Default | Meaning |
|---|---|---|
| `CORTEX_DIR` | `~/ia-cortex` | Cortex path |
| `VERSION` | — | Installed version |
| `CONTENT_LANG` | `en` | Language of stored content |
| `RULES_TARGET` | `my-rules` | Where `rules add` writes: `my-rules` or `claude` |
| `BACKUP_MAX_MB` | `50` | Size limit of `backup-configs/` |
| `SYNC_BACKUPS` | `no` | Whether `backup-configs/` goes to Git |

**Backups:** a file is copied only if it changed since its last copy (an
unchanged copy is moved to the new date). Over `BACKUP_MAX_MB`, the oldest
copies are deleted first, **never the latest copy of each file**.

**Health check:** `scripts/check.sh` (read only, no network) reports ✓ / ! / ✗
for config, cortex files and versions, Claude block, OpenCode paths, command,
every index (size, broken links, unindexed notes, depth, names), note headers,
estimated per-session tokens, Git state, secrets hook and backups. Exit code 1
if there are errors.

All scripts accept `--lang es|en` (default: your system language).

## Updating (and coming from v1)

Pull the new version and run `install.sh`. The plan shows `2.0.0 -> 2.1.0` (and
warns if you are installing an **older** version). `INSTRUCTIONS.md` and
`GUIDE.md` are regenerated (previous copy in `backup-configs/ia-cortex/`);
`MY-RULES.md` and your notes are never touched.

**Coming from v1 (Spanish names):** the installer migrates automatically, with
your OK, using `git mv` to keep history:

| v1 | v2 |
|---|---|
| `INSTRUCCIONES.md` | `INSTRUCTIONS.md` + `GUIDE.md` (old one backed up) |
| `INDICE.md`, `temas/` | `INDEX.md`, `topics/` (index links updated) |
| `MIS-NORMAS.md` | `MY-RULES.md` |
| `instalar-ia-cortex.sh`… | `install.sh`, `uninstall.sh`, `check.sh`, `sync.sh` |

## Uninstall

```bash
<cortex>/scripts/uninstall.sh
```
Removes only what ia-cortex added (the `CLAUDE.md` block, the OpenCode paths,
the `/ia-cortex` command, `~/.config/ia-cortex`), with a backup of each file.
**Your cortex folder and notes are never deleted.** Run `install.sh` again to
reconnect.

## Limitations and FAQ

- **The agent follows the rules, but nothing forces it to.** `check.sh` catches
  most slips (unindexed notes, missing headers, oversized indexes).
- **Linux only** for now (GNU `sed`/`find`/`awk`).
- `opencode.jsonc` (with comments) is not edited automatically.
- **Claude.ai web/app chats do not use the cortex**: it is for Claude Code
  (terminal and IDE extensions) and OpenCode.
- **Does it replace Claude Code's own auto-memory?** No, they coexist: the
  cortex is the source of truth; the agent's own memory is for the current
  session or project.
- **How many tokens?** Around 570 per session (approx. estimate by `check.sh`;
  exact figure with `/context` in Claude Code).

## Tests

```bash
tests/run.sh          # all (about 15 s)
tests/run.sh sync     # only tests whose name contains "sync"
```
Every test runs in a temporary `HOME`, so your real configuration is never
touched. Covers personal data, version consistency, default path, install, reinstall, `--dry-run`, special paths, broken markers,
OpenCode edge cases, v1 migration, older-version warning, Git and secrets hook,
GitHub without login, backups, sync with conflicts, index checks, languages and
uninstall (115 checks). Run it before publishing a new version.

**Keep personal data out of the repo:** the tests fail if any private IP
(`192.168.x.x`, `10.x.x.x`, `172.16-31.x.x`) appears in the published files; use
documentation addresses (`192.0.2.x`) in examples. You can also list your own
words (company name, hostnames, paths) one per line in
`tests/personal-strings.txt`: the tests will fail if any of them appears. That
file is in `.gitignore`, so the list itself is never published.

## License

Copyright (C) 2026 Xosé Brais Noya García ([@xoseng](https://github.com/xoseng)).

Licensed under the [GNU General Public License v3.0 or later](LICENSE). You can
use, study, share and modify it freely. If you distribute a modified version,
it must also be licensed under the GPL v3 and come with its source code.
