# ia-cortex

**Memoria compartida y local en Markdown para tus agentes de IA (Claude Code y OpenCode).**

🇬🇧 [Read in English](README.md) · 📖 [Manual](docs/MANUAL.es.md) · [Cambios](CHANGELOG.es.md)

Tu agente lo olvida todo entre sesiones. ia-cortex le da una memoria que es
tuya: ficheros Markdown en una carpeta de tu disco, sincronizados (si quieres)
con un repo privado de Git. El agente busca antes de preguntarte, te propone
guardar lo que aprende y nunca escribe nada sin tu OK.

- **Normas, no un programa:** normas cortas y claras para que el agente razone solo.
- **Tuya y portable:** Markdown normal, sin base de datos ni servicios.
- **Gasta pocos tokens:** unos **600 tokens** por sesión, tengas 10 notas o
  600. El detalle solo se lee cuando hace falta.
- **Segura por diseño:** enseña un plan y espera tu OK, copia cada fichero de
  configuración antes de tocarlo, nunca usa `sudo` y bloquea los push con secretos.
- **Opcional y proporcional:** `topics/` para el conocimiento general; cuando
  los quieras, `projects/` para lo que solo importa en un proyecto, y agentes
  (orquestador, implementador, reviewer, tester) instalados solo donde se usan.

```
ia-cortex/
├── INSTRUCTIONS.md · MY-RULES.md · INDEX.md   ← se cargan siempre (pequeños)
├── GUIDE.md                                   ← solo se lee al escribir
├── topics/      ← conocimiento general, por áreas con su propio índice
├── projects/    ← una carpeta por proyecto
├── agents/      ← tu catálogo de agentes
└── scripts/     ← scripts, comando /ia-cortex, plantillas de agentes, manual
```

## Requisitos
Linux con `bash` 4+ (herramientas GNU), Claude Code y/o OpenCode.
Recomendados: `git` y `jq`. Opcionales: `gh` (repo privado en GitHub),
`gitleaks` (revisión completa de secretos), `glow` (manual más bonito). En
Arch: `sudo pacman -S git jq github-cli gitleaks glow`.

## Instalar
```bash
git clone https://github.com/xoseng/ia-cortex.git
cd ia-cortex
./install.sh            # o: ./install.sh --lang es
./install.sh --dry-run  # solo enseña el plan, no cambia nada
```
Después, en Claude Code u OpenCode: `/ia-cortex help`. Compruébalo con
`/context` (Claude Code) o `scripts/check.sh`.

**Actualizar:** `/ia-cortex version` y después
`<cortex>/scripts/update.sh update` (solo etiquetas publicadas, con el plan y
el OK de siempre). Desde la 2.x, el instalador solo añade las carpetas vacías
`projects/` y `agents/`.

**Todo lo demás** (conceptos, cada comando con ejemplos, flujos típicos,
agentes, configuración, cada aviso de `check` y su arreglo):
📖 **[el manual](docs/MANUAL.es.md)**, también en la terminal con
`scripts/manual.sh`.

## Tests
```bash
tests/run.sh          # todos
tests/run.sh sync     # solo los que tienen "sync" en el nombre
```
Cada test usa un `HOME` temporal: tu configuración real nunca se toca.
Pásalos antes de publicar una versión nueva.

**Sin datos personales en el repo:** los tests fallan si en los ficheros
publicados aparece una IP privada (`192.168.x.x`, `10.x.x.x`,
`172.16-31.x.x`); en los ejemplos usa direcciones de documentación
(`192.0.2.x`). Además, puedes poner tus propias palabras (nombre de la
empresa, nombres de equipos, rutas), una por línea, en
`tests/personal-strings.txt`: los tests fallarán si aparece alguna. Ese
fichero está en el `.gitignore`, así que la lista nunca se publica. Para
crearla: `cp tests/personal-strings.example.txt tests/personal-strings.txt`.

## Licencia

Copyright (C) 2026 Xosé Brais Noya García ([@xoseng](https://github.com/xoseng)).

Publicado bajo la [GNU General Public License v3.0 o posterior](LICENSE). Puedes
usarlo, estudiarlo, compartirlo y modificarlo libremente. Si distribuyes una
versión modificada, tiene que seguir siendo GPL v3 e ir acompañada de su código
fuente.
