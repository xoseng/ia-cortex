<!-- ia-cortex:flow v3.0.0 (read only when exporting) -->
# ia-cortex: export (share a topic or project with someone)

1. What: `/ia-cortex export <topic area|note|project>`. Propose the content:
   - the notes of that area or project (with their INDEX.md);
   - for a project, its related topics only if they are needed to understand
     it (ask: the other person may have their own);
   - agents used by the project, optional.
   Never: MY-RULES.md, INSTRUCTIONS.md, GUIDE.md, backup-configs/, scripts/.
   The user adds or removes items.
2. Where: default `<current folder>/ia-cortex-<name>-<YYYY-MM-DD>/`; a zip of
   it too if the user wants it (`zip -r`, if installed).
3. Show the plan (each file and its destination) and wait for OK.
4. Build the package: copy each file to `files/<its path in the cortex>` and
   write IMPORT.md:
     <!-- ia-cortex:package v1 -->
     # ia-cortex package: <name>
     - ia-cortex version: <VERSION of ~/.config/ia-cortex/config>
     - Created: YYYY-MM-DD
     - What it is: <1-2 lines>

     ## Files
     | In the package | Destination in the cortex | What it is |
     |---|---|---|
     | files/projects/shop/INDEX.md | projects/shop/INDEX.md | project index |

     ## Index lines
     - projects/INDEX.md: `- [Shop](shop/INDEX.md): web shop`

     ## Not included
     - topics/web/ (referenced by Related topics; the importer may have their own)
5. Run `<cortex path>/scripts/scan.sh <package folder>`. Secrets: stop and
   show them; they must be removed from the package (and from the cortex)
   before sharing. Sensitive data (internal IPs, e-mails, home paths): list
   them and ask the user whether to keep, replace or remove each one in the
   package (never change the cortex for this).
6. Tell the user where the package is and that the other person imports it
   with `/ia-cortex import <path>`.
