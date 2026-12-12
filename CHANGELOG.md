# Changelog

Newest first. `scripts/update.sh` shows the sections newer than your version.
🇪🇸 [En castellano](CHANGELOG.es.md)

## v3.0.0
- **topics / projects / agents.** `projects/<name>/` holds what only matters in
  one project; `topics/` stays for general knowledge. Each fact is classified
  ("would it help outside this project?") and lives in one place, with
  `Related topics:` / `Related projects:` links. Archived projects are not
  loaded or listed. Coming from 2.x, `projects/` and `agents/` are created
  empty; notes are not touched.
- **Agents:** base templates (orchestrator, implementer, reviewer, tester),
  your catalog in `agents/`, and `agents.sh` to generate the Claude Code and
  OpenCode (V2) formats, only in the project that uses them unless you ask for
  `--global`. YAML headers validated by `check.sh` and the tests.
- **New commands:** `/ia-cortex init project`, `projects`, `agents`, `repair`,
  `export`, `import`, `version`, `update`, `manual`.
- **New scripts:** `update.sh` (latest version and update from its tag, never
  from `main`), `agents.sh`, `scan.sh` (secrets and sensitive data before
  sharing), `manual.sh`.
- **Manual** in `docs/` (English and Spanish), short README and help.
- `check.sh`: projects, agents, broken `Related` references, project status,
  unpushed commits, old secrets hook.
- Fix: the secrets pre-push hook no longer lets a push through unchecked when
  the remote commit is not on this machine (it checks the whole history).
- `uninstall.sh` warns about unpushed or uncommitted work and removes the
  global agents it generated.
- The title of the block in `~/.claude/CLAUDE.md` follows `CONTENT_LANG`
  (English by default).
- `tests/personal-strings.example.txt`: template for your own list of private words.

## v2.0.2
- Quoted YAML header in the `/ia-cortex` command (strict readers failed on it).
- `LICENSE` file; bilingual comments in the scripts.

## v2.0.1
- Backups skip Claude's skills cache, are never duplicated and have a size limit.
- Managed cortex `README.md`, confirmation before pushing backups, calibrated
  token estimate, `topics add` with an explicit target.

## v2.0.0
- English names (`INSTRUCTIONS.md`, `INDEX.md`, `topics/`...) with automatic
  migration from v1, layered indexes, `GUIDE.md` read only when writing,
  `/ia-cortex` command, `check.sh`, `sync.sh`, secrets hook, tests.
