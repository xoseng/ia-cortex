# ia-cortex

**Shared, local Markdown memory for your AI coding agents (Claude Code and OpenCode).**

🇪🇸 [Leer en castellano](README.es.md) · 📖 [Manual](docs/MANUAL.md) · [Changelog](CHANGELOG.md)

Your agent forgets everything between sessions. ia-cortex gives it a memory
that you own: plain Markdown files in a folder on your disk, optionally synced
with a private Git repo. The agent looks things up before asking you, proposes
storing what it learns, and never writes anything without your OK.

- **Rules, not a program:** short, clear rules so the agent reasons by itself.
- **Yours and portable:** plain Markdown, no database, no service.
- **Cheap in tokens:** about **600 tokens** per session, whether you have 10
  notes or 600. Details are read only when needed.
- **Safe by design:** shows a plan and waits for your OK, backs up every config
  file before touching it, never uses `sudo`, blocks pushes that contain secrets.
- **Optional and proportional:** `topics/` for general knowledge; when you
  want them, `projects/` for what only matters in one project, and agents
  (orchestrator, implementer, reviewer, tester) installed only where they are used.

```
ia-cortex/
├── INSTRUCTIONS.md · MY-RULES.md · INDEX.md   ← always loaded (small)
├── GUIDE.md                                   ← read only when writing
├── topics/      ← general knowledge, in areas with their own index
├── projects/    ← one folder per project
├── agents/      ← your agent catalog
└── scripts/     ← scripts, /ia-cortex command, agent templates, manual
```

## Requirements
Linux with `bash` 4+ (GNU tools), Claude Code and/or OpenCode. Recommended:
`git` and `jq`. Optional: `gh` (private GitHub repo), `gitleaks` (thorough
secrets check), `glow` (nicer manual). On Arch:
`sudo pacman -S git jq github-cli gitleaks glow`.

## Install
```bash
git clone https://github.com/xoseng/ia-cortex.git
cd ia-cortex
./install.sh            # or: ./install.sh --lang es
./install.sh --dry-run  # only show the plan, change nothing
```
Then, in Claude Code or OpenCode: `/ia-cortex help`. Check it with
`/context` (Claude Code) or `scripts/check.sh`.

**Update:** `/ia-cortex version`, then `<cortex>/scripts/update.sh update`
(only published tags, with the usual plan and OK). Coming from 2.x, the
installer just adds the empty `projects/` and `agents/` folders.

**Everything else** (concepts, every command with examples, typical workflows,
agents, configuration, every `check` warning and its fix):
📖 **[the manual](docs/MANUAL.md)**, also in the terminal with
`scripts/manual.sh`.

## Tests
```bash
tests/run.sh          # all
tests/run.sh sync     # only tests whose name contains "sync"
```
Every test runs in a temporary `HOME`: your real configuration is never
touched. Run them before publishing a new version.

**Keep personal data out of the repo:** the tests fail if a private IP
(`192.168.x.x`, `10.x.x.x`, `172.16-31.x.x`) appears in the published files;
use documentation addresses (`192.0.2.x`) in examples. You can also list your
own words (company name, hostnames, paths) one per line in
`tests/personal-strings.txt`: the tests will fail if any of them appears. That
file is in `.gitignore`, so the list itself is never published. To start it:
`cp tests/personal-strings.example.txt tests/personal-strings.txt`.

## License

Copyright (C) 2026 Xosé Brais Noya García ([@xoseng](https://github.com/xoseng)).

Licensed under the [GNU General Public License v3.0 or later](LICENSE). You can
use, study, share and modify it freely. If you distribute a modified version,
it must also be licensed under the GPL v3 and come with its source code.
