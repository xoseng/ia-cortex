<!-- ia-cortex:flow v3.0.0 (read only when repairing the cortex) -->
# ia-cortex: repair

Finds what is lost or broken in topics/, projects/ and agents/ and proposes
the fix. It never deletes a note, folder or agent, and writes nothing without OK.

1. Run `<cortex path>/scripts/check.sh` and take, from "Indexes and notes":
   folders without INDEX.md, indexes not linked from the index above, files
   with no entry in any index, index links to files that do not exist, and
   broken `Related` references.
2. Orphan file (note or agent): read its header and first lines and propose
   its index line ("- [Title](file.md): what it contains") in the INDEX.md of
   its folder.
3. Folder without INDEX.md: propose an INDEX.md with one line per file, and
   its line in the index above. Missing projects/INDEX.md or agents/INDEX.md:
   the same, plus its line in the root INDEX.md.
4. Index link to a missing file: search the cortex for a file with that name
   (it may have been moved or renamed) and propose fixing the link; if there
   is none, propose removing the line.
5. Broken `Related topics:` / `Related projects:` reference (typical after
   sharing a topic or project with someone): say what is missing and offer,
   per reference, to remove it, keep it (e.g. it will be imported later) or
   point it to an existing one with a similar name.
6. Show everything together (file, exact line, action) and wait for OK. The
   user may accept some items only. Then write, run check.sh again, report
   what is left, and propose a commit if the cortex uses git.
