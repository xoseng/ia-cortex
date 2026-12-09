---
description: "Manage the ia-cortex memory (topics, rules, sync, check). E.g.: /ia-cortex topics"
---
<!-- ia-cortex:comando v2.0.2 -->
ia-cortex command. Arguments received: "$ARGUMENTS"

**Cortex path:** the "Cortex path" line in INSTRUCTIONS.md. If missing, read
`CORTEX_DIR` in `~/.config/ia-cortex/config`. If that does not exist either,
say ia-cortex is not installed and stop.
Reply to the user in their language. Anything you WRITE into the cortex goes in
the "Content language" of INSTRUCTIONS.md.

Format: `/ia-cortex <group> [action] [arguments]`. Spanish words are accepted
too (shown in brackets).

## No arguments, `help` (ayuda)
Reply ONLY with the help block in the user's language, copied verbatim:

```
ia-cortex v2.0.2 · shared memory for your AIs

TOPICS (notes in topics/, grouped in areas)
  /ia-cortex topics                  tree of areas and notes (read only)
  /ia-cortex topics homelab          one area only
  /ia-cortex topics show homelab/nas show a note (or use its number)
  /ia-cortex topics add <text>       store something new (suggests the area)
  /ia-cortex topics add homelab/nas <text>   ...straight into that area/note
  /ia-cortex topics edit 3 <change>  edit a note
  /ia-cortex topics mv 3 study       move a note or area
  /ia-cortex topics rm 3             delete a note

RULES (M = MY-RULES.md, G = general rules in CLAUDE.md)
  /ia-cortex rules                   all rules, numbered, flags clashes
  /ia-cortex rules add <text>        add (MY-RULES.md by default;
                                     --pc to keep it on this machine only)
  /ia-cortex rules edit M2 <change>
  /ia-cortex rules rm G3

OTHER
  /ia-cortex sync                    sync with GitHub (start and end of day)
  /ia-cortex check                   cortex health check
  /ia-cortex help                    this help

Nothing changes until you see the change and say OK.
You can also just ask in your own words: "what topics do I have?"
```

```
ia-cortex v2.0.2 · memoria compartida para tus IAs

TEMAS (notas en topics/, organizadas por áreas)
  /ia-cortex temas                   árbol de áreas y notas (solo lectura)
  /ia-cortex temas homelab           solo un área
  /ia-cortex temas ver homelab/nas   ver una nota (o por su número)
  /ia-cortex temas add <texto>       guardar algo nuevo (te propone el área)
  /ia-cortex temas add homelab/nas <texto>   ...directo en esa área/nota
  /ia-cortex temas edit 3 <cambio>   editar una nota
  /ia-cortex temas mv 3 study        mover una nota o área
  /ia-cortex temas rm 3              borrar una nota

NORMAS (M = MY-RULES.md, G = generales de CLAUDE.md)
  /ia-cortex normas                  todas, numeradas, con avisos de choques
  /ia-cortex normas add <texto>      añadir (por defecto a MY-RULES.md;
                                     --pc para dejarla solo en este equipo)
  /ia-cortex normas edit M2 <cambio>
  /ia-cortex normas rm G3

OTROS
  /ia-cortex sync                    sincronizar con GitHub (al empezar y al terminar)
  /ia-cortex check                   estado del cortex
  /ia-cortex help                    esta ayuda

Nada cambia hasta que veas el cambio y digas OK.
También puedes pedirlo con tus palabras: "¿qué temas tengo?"
```

## `topics` (temas): notes in `topics/`
Notes are grouped in areas (folders with their own INDEX.md); see GUIDE.md.
A note is referred to by its path inside `topics/` without `.md` (e.g.
`homelab/nas`), by its number in the `topics` list, or by its index text; if
several match, ask which one.
- **`topics [area]`**: READ ONLY. Numbered tree from INDEX.md (or from the
  given area): areas with their note count and, below, each note with its
  `status` and `updated` date (from its header; if missing, "no header").
  Mark "review" when `updated` is over 6 months old; highlight `obsolete` ones.
  With many notes, show only areas and offer to open one. Then warn about notes
  without header or index entry, broken links and indexes over 30 entries.
- **`topics show <note>`** (ver): show the note as is.
- **`topics add [<target>] <text>`** (guardar, añadir): follow GUIDE.md.
  If the first word after `add` is a path (lowercase words joined by `/`, e.g.
  `homelab/nas`, or an area ending in `/`, e.g. `homelab/`), it is the target:
  `area/note` = that note (create it, or update it if it exists); `area/` = that
  area, you choose the note name. Use the target as given: do not propose another
  area (only warn if it breaks GUIDE.md, e.g. more than 2 levels). Without a
  target, propose the area (or a new one). In both cases show the file, exact
  text and index lines; wait for OK.
- **`topics edit <note> [change]`** (editar): show the note; if no change is
  given, ask. Show before/after and wait for OK. Update the header (add it if
  missing). If what it covers changes, propose updating its index line.
- **`topics mv <note|area> <target>`** (mover): propose the move with `git mv`
  and the changes to every affected index; wait for OK.
- **`topics rm <note>`** (borrar): show the note and the index line to delete;
  if the area becomes empty, propose removing its folder, INDEX.md and its line
  in the index above. Wait for an explicit OK. With git it can be recovered.

## `rules` (normas): the rules the AI follows
- **`rules`**: READ ONLY. Show them grouped by origin:
  1. **ia-cortex base** (`INSTRUCTIONS.md` and `GUIDE.md`, with version):
     summary by section. Not editable: overwritten on update.
  2. **My cortex rules** (`MY-RULES.md`): numbered M1, M2…
  3. **General rules** (rules section of `~/.claude/CLAUDE.md` and, if it
     exists, `~/.config/opencode/AGENTS.md`): numbered G1, G2…
  Finally flag duplicated or contradictory rules (e.g. "M2 contradicts G4").
- **`rules add <text>`** (añadir): the target is `RULES_TARGET` in
  `~/.config/ia-cortex/config` (default `my-rules`):
  - `my-rules` → `MY-RULES.md` (goes to git: all machines).
  - `claude` → rules section of `~/.claude/CLAUDE.md` (this machine only).
  `--pc` (or "only on this PC") forces CLAUDE.md; `--all` (or "on all my
  machines") forces MY-RULES.md. Do not ask for the target: apply the rule.
  MY-RULES.md is written in the content language. Warn if it duplicates or
  contradicts another rule. Show the change (file and text) and wait for OK.
- **`rules edit <M1|G3> [change]`** (editar): before/after, wait for OK.
- **`rules rm <M1|G3>`** (borrar): show which one and wait for OK.
- To change a base rule: never edit INSTRUCTIONS.md or GUIDE.md; propose adding
  to MY-RULES.md a rule that overrides it.
- Before touching `~/.claude/CLAUDE.md` or any config file, back it up as
  GUIDE.md says ("Config backups").

## `sync`
Run `<cortex path>/scripts/sync.sh` and summarize the result (commits pulled
and pushed). If the script asks whether to commit pending changes, pass the
question and its file list to the user.
If it ends with a CONFLICT (or one is half-done), help to solve it:
- Show each conflicting file with both versions (this machine and the other).
- In INDEX.md files and notes, merging both versions without duplicate lines
  is usually enough; if a note has different facts (e.g. two IPs), ask which
  one is right.
- Show the final result and wait for OK. Then write the file, `git add` and
  `git rebase --continue`, and run the script again.
- If the user prefers to undo: `git rebase --abort` (back to before the sync).

## `check`
Run `<cortex path>/scripts/check.sh` and briefly explain each error and
warning and how to fix it. Do not fix anything without OK.

## Anything else
Say in one line that it is not a valid command and show the help above.

**Always:** never write, move or delete anything without showing the change
first and getting OK. Never show passwords, tokens or keys. If the cortex uses
git, propose a commit after any change to it; push only with OK.
