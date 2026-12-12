# Registro de cambios

Lo más nuevo arriba. `scripts/update.sh` enseña las secciones más nuevas que tu versión.
🇬🇧 [In English](CHANGELOG.md)

## v3.0.0
- **topics / projects / agents.** `projects/<nombre>/` guarda lo que solo
  importa en un proyecto; `topics/` sigue para el conocimiento general. Cada
  dato se clasifica ("¿me serviría fuera de este proyecto?") y vive en un solo
  sitio, con enlaces `Related topics:` / `Related projects:`. Los proyectos
  archivados no se cargan ni salen en las listas. Desde la 2.x, `projects/` y
  `agents/` se crean vacías; las notas no se tocan.
- **Agentes:** plantillas base (orquestador, implementador, reviewer, tester),
  tu catálogo en `agents/`, y `agents.sh` para generar los formatos de Claude
  Code y OpenCode (V2), solo en el proyecto que los usa salvo que pidas
  `--global`. Cabeceras YAML validadas por `check.sh` y los tests.
- **Comandos nuevos:** `/ia-cortex init project`, `projects`, `agents`,
  `repair`, `export`, `import`, `version`, `update`, `manual`.
- **Scripts nuevos:** `update.sh` (última versión y actualizar desde su
  etiqueta, nunca desde `main`), `agents.sh`, `scan.sh` (secretos y datos
  sensibles antes de compartir), `manual.sh`.
- **Manual** en `docs/` (inglés y castellano), README y ayuda cortos.
- `check.sh`: proyectos, agentes, referencias `Related` rotas, estado de los
  proyectos, commits sin subir, hook de secretos antiguo.
- Arreglo: el hook pre-push de secretos ya no deja pasar un push sin revisar
  cuando el commit remoto no está en este equipo (revisa todo el historial).
- `uninstall.sh` avisa del trabajo sin subir o sin commit y quita los agentes
  globales que generó.
- El título del bloque de `~/.claude/CLAUDE.md` sigue `CONTENT_LANG`
  (inglés por defecto).
- `tests/personal-strings.example.txt`: plantilla para tu lista de palabras privadas.

## v2.0.2
- Cabecera YAML del comando `/ia-cortex` entre comillas (los lectores estrictos fallaban).
- Fichero `LICENSE`; comentarios bilingües en los scripts.

## v2.0.1
- Los backups no copian la caché de skills de Claude, no se duplican y tienen
  límite de tamaño.
- `README.md` del cortex gestionado, confirmación antes de subir los backups,
  estimación de tokens calibrada, `topics add` con destino explícito.

## v2.0.0
- Nombres en inglés (`INSTRUCTIONS.md`, `INDEX.md`, `topics/`...) con migración
  automática desde la v1, índices por niveles, `GUIDE.md` solo al escribir,
  comando `/ia-cortex`, `check.sh`, `sync.sh`, hook de secretos y tests.
