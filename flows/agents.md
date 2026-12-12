<!-- ia-cortex:flow v3.0.0 (read only when working with agents) -->
# ia-cortex: agents

Agents are Markdown files: optional, editable by hand, no project needed.
- Base templates (scripts/agent-templates/, never edit them): implementer,
  reviewer, tester (subagents) and orchestrator (the main session).
- Catalog: agents/<name>.md, one line each in agents/INDEX.md. A copy for one
  project only: projects/<project>/agents/<name>.md, listed in that project's
  INDEX.md.
- scripts/agents.sh turns a neutral file into each AI's format. It only
  writes agent files (never any setting of Claude or OpenCode), and never
  touches a file it did not generate.

## Neutral format
Header between `---` lines, every value in double quotes:
- `name` (= file name, lowercase-with-hyphens), `description` (what it does
  and when to use it: one or two lines, because Claude loads it in every
  session where the agent is installed), `role` (`subagent` | `primary`),
  `base` (template it comes from).
- Claude: `claude-model` (sonnet | opus | haiku | fable | inherit | a
  claude-... id), `claude-effort` (low | medium | high | xhigh | max),
  `claude-tools` (e.g. "Read, Grep, Glob, Bash"; empty = all).
- OpenCode: `opencode-model` (provider/model or provider/model#variant),
  `opencode-edit` and `opencode-shell` (allow | ask | deny),
  `opencode-shell-allow` (commands allowed when shell is ask or deny, e.g.
  "git diff*, git log*").
- Empty value = the AI's default (model: the one of the main session).
Below the header: the agent's instructions.

## `agents list`
Run `scripts/agents.sh list [--project <folder>]` and summarize it.

## `agents add [name] [from <template|agent>]`
Also "save this agent with this project's settings".
1. If no name was given, ask it (e.g. `reviewer-erp`). Ask whether it goes to
   the catalog (default) or only to the current project.
2. Start from the given template or agent (default: the base template of the
   same job). Change `name`, `base`, `description`, and in the body add a
   short "## Project" section with only what this agent needs (paths, test
   command, what not to touch); the rest is already in the project INDEX.md.
3. Model and effort: what the user says. If nothing, propose them and say
   why: a strong model for implementing; a cheaper one for reviewing and
   testing; empty (default) for small work. Fill in the OpenCode fields only
   if the user uses OpenCode and says the provider.
4. Show the whole file and the index line, wait for OK, write them, and run
   `scripts/agents.sh check <file>`.
5. Offer to install it (below).

## `agents install <name> [--project <folder> | --global]`
- Default: the current project (`--project <its folder>`). `--global` only if
  the user asks; then warn that Claude loads its description in every session.
- Run it with `--dry-run`, show the plan, get OK, then run it with `--yes`.
- After editing an agent's file in the cortex, install it again.
- The orchestrator is not generated for Claude (it is the main session): the
  project INDEX.md says "Orchestrator: follow <path of its file>".

## `agents rm <name>`
Ask what to remove, and show it before doing it:
- Generated copies: `scripts/agents.sh rm <name> --project <folder> | --global`
  (dry run first, then `--yes`).
- The agent itself: its file and its index line. First search projects/ for
  projects that use it and warn.

## Writing good agents
- One job per agent, short, in the content language. Say what it must not do
  and what to report.
- Subagents do not see the conversation: the task must carry everything, or
  point to the project INDEX.md.
- Every subagent says "Never write to the cortex. Do not launch other
  agents.": only the orchestrator talks to the user and chains agents.
- Never put passwords, tokens or keys in an agent.
