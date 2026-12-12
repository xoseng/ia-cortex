---
description: "Manage the ia-cortex memory (topics, projects, agents, rules, sync, check). E.g.: /ia-cortex topics"
---
<!-- ia-cortex:comando v3.0.0 -->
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
ia-cortex v3.0.0 · shared memory for your AIs

  topics [show|add|edit|mv|rm]      general knowledge (topics/)
  projects [show|archive|unarchive] one-project knowledge (projects/)
  init project                      start a project, question by question
  agents [list|add|install|rm]      agent catalog (agents/)
  rules [add|edit|rm]               the rules the AI follows
  sync · check · repair             sync with GitHub · health check · fix
  export · import                   share a topic or project with someone
  version · update · manual         versions · update · full manual

E.g.: /ia-cortex topics add homelab/nas <text>
Nothing changes until you see the change and say OK.
You can also just ask in your own words. Full manual: /ia-cortex manual
```

```
ia-cortex v3.0.0 · memoria compartida para tus IAs

  temas [ver|add|editar|mover|borrar]          conocimiento general (topics/)
  proyectos [ver|archivar|desarchivar]         de un solo proyecto (projects/)
  iniciar proyecto                             empezar un proyecto, pregunta a pregunta
  agentes [list|add|instalar|quitar]           catálogo de agentes (agents/)
  normas [add|editar|borrar]                   las normas que sigue la IA
  sync · check · reparar                       sincronizar · estado · arreglar
  exportar · importar                          compartir un tema o proyecto
  version · actualizar · manual                versiones · actualizar · manual completo

Ej.: /ia-cortex temas add homelab/nas <texto>
Nada cambia hasta que veas el cambio y digas OK.
También puedes pedirlo con tus palabras. Manual completo: /ia-cortex manual
```

## `manual`
Do not load the manual into the conversation. Tell the user, in one or two
lines: `! <cortex path>/scripts/manual.sh` in Claude Code (or in a terminal),
or `manual.sh --web` to open it on GitHub. If they ask a concrete question,
read only the matching section of `<cortex path>/scripts/docs/MANUAL.md` (or
MANUAL.es.md) and answer.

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

## `projects` (proyectos): what only matters in one project
A project is a folder `projects/<name>/` with its own INDEX.md (see GUIDE.md).
- **`projects`**: READ ONLY. Numbered list from projects/INDEX.md with each
  project's one-line summary, `updated` date and note count. Archived ones are
  not listed: only say how many there are (projects/ARCHIVED.md).
- **`projects show <name>`** (ver): show its INDEX.md as is.
- **`projects archived`** (archivados): READ ONLY list from projects/ARCHIVED.md.
- **`projects archive <name>`** (archivar): set `status: archived` in its
  INDEX.md and move its line from projects/INDEX.md to projects/ARCHIVED.md
  (create it if missing, with the line `- [Archived projects](ARCHIVED.md):
  not loaded, open only if asked` in projects/INDEX.md). Its notes stay. Show
  the change and wait for OK.
- **`projects unarchive <name>`** (desarchivar): the reverse.
- **`init project [name]`** (iniciar proyecto): read
  `<cortex path>/scripts/flows/init-project.md` and follow it.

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

## `repair` (reparar)
Read `<cortex path>/scripts/flows/repair.md` and follow it.

## `export`, `import` (exportar, importar)
To share a topic or project with someone: read
`<cortex path>/scripts/flows/export.md` or `.../flows/import.md` and follow it.

## `check`
Run `<cortex path>/scripts/check.sh` and briefly explain each error and
warning and how to fix it. Do not fix anything without OK.

## `agents` (agentes)
Read `<cortex path>/scripts/flows/agents.md` and follow it (`list` (lista),
`add` (añadir), `install` (instalar), `rm` (quitar, borrar)).

## `version`, `update` (versión, actualizar)
- **`version`**: run `<cortex path>/scripts/update.sh version` and report both
  versions in one or two lines.
- **`update`**: run `update.sh version` first. If there is a new version, tell
  the user to run the update themselves, because it asks questions (its plan and
  the installer's): in Claude Code `! <cortex path>/scripts/update.sh update`,
  otherwise in a terminal. Never run `install.sh` from a download yourself.

## Anything else
Say in one line that it is not a valid command and show the help above.

**Always:** never write, move or delete anything without showing the change
first and getting OK. Never show passwords, tokens or keys. If the cortex uses
git, propose a commit after any change to it; push only with OK.
