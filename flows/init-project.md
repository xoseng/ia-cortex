<!-- ia-cortex:flow v3.0.0 (read only when starting a project) -->
# ia-cortex: init project

You act as the project lead. Optional: the user may also give all the
answers at once, or create the files by hand; then skip what is answered.
Ask ONE question at a time, each with a default proposal the user can accept
with "ok". Be proportional: a small script gets a short INDEX.md and no agents.

## Questions
1. Name and path. Name: lowercase-with-hyphens. Default path:
   <current folder>/<name> (e.g. in /srv/projects -> /srv/projects/candy-shop).
   If the current folder already is the project, propose the folder itself.
2. What it is, in 1-2 sentences.
3. Related topics: propose the ones that fit from INDEX.md (and area indexes),
   and where else to get information (docs, servers, repos).
4. Type: small script / application / change to something existing /
   documentation.
5. Production: does it touch production? What must not be touched? How is it
   deployed?
6. Language or stack, and how it is tested.
7. Agents, with the reason, proportional:
   - small -> none (the main session does everything);
   - medium -> implementer + reviewer;
   - large or touching production -> implementer + reviewer + tester.
   The main session is the orchestrator whenever there are agents.
   Model and effort per agent: what the user says; if nothing, propose and
   explain (strong model for implementing; cheaper one for reviewing and
   testing; Claude `claude-model` / `claude-effort`, OpenCode
   `opencode-model` as provider/model#variant).
8. For each agent: base template / an agent from the catalog / a new one now
   (scripts/flows/agents.md).
9. Own rules: commits with or without OK, branches, what not to touch.
10. Summary of everything that will be created (each file with its full
    text, and each command), and wait for OK before writing anything.

## What is created (after OK)
- projects/<name>/INDEX.md:
    ---
    updated: YYYY-MM-DD
    status: active
    ---
    # <Name>
    <what it is>

    - Code: <path>
    - Type: <type>
    - Production: <no | yes: what not to touch, how it is deployed>
    - Stack and tests: <stack; test command>
    - Rules: <own rules>
    - Team: <none | Orchestrator: follow <cortex>/scripts/agent-templates/orchestrator.md
      (or its project copy); implementer (<model>, <effort>), reviewer (...)>
    Related topics: <topics/...>

    ## Notes
    <one line per note, added as they appear>
- A line in projects/INDEX.md (create it if missing, and link it from the
  root INDEX.md: `- [Projects](projects/INDEX.md): active projects`), and
  `Related projects: projects/<name>/` in each related topic note.
- In the project folder (create it if needed), a CLAUDE.md that points ONLY to
  the project INDEX.md. If CLAUDE.md already exists, add the block at the end
  and change nothing else (back it up first as GUIDE.md says):
    <!-- ia-cortex:project start -->
    ## Project memory (ia-cortex)
    @<cortex path>/projects/<name>/INDEX.md
    <!-- ia-cortex:project end -->
  (Spaces in the path are escaped with `\` for Claude.) If the user uses
  OpenCode, the same block in AGENTS.md with the line
  `Read <cortex path>/projects/<name>/INDEX.md first: facts, rules and team.`
  instead of the `@` line (OpenCode does not read `@` imports).
- The chosen agents: `scripts/agents.sh install <agent> --project <path>`
  (dry run, then `--yes`).
- If the cortex uses git, propose a commit. Commit the project folder only if
  the user asks.

## Before ending
Tell the user in 2-3 lines what was created and how to work: open Claude
Code or OpenCode in the project folder; the project INDEX.md loads by itself.
