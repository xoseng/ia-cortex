# Manual de ia-cortex (v3.0.0)

🇬🇧 [Read in English](MANUAL.md) · [README](../README.es.md)

Este manual nunca se carga en una sesión de IA (cuesta 0 tokens). Ábrelo con
`<cortex>/scripts/manual.sh` (glow o less), `manual.sh --web` (GitHub) o
`/ia-cortex manual`.

## Contenido
1. [Conceptos](#1-conceptos)
2. [Instalar, actualizar, desinstalar](#2-instalar-actualizar-desinstalar)
3. [El comando `/ia-cortex`](#3-el-comando-ia-cortex)
4. [Scripts](#4-scripts)
5. [Flujos típicos](#5-flujos-típicos)
6. [Agentes](#6-agentes)
7. [Configuración](#7-configuración)
8. [Avisos de `check` y cómo arreglarlos](#8-avisos-de-check-y-cómo-arreglarlos)
9. [Seguridad](#9-seguridad)

---

## 1. Conceptos

ia-cortex es una carpeta de ficheros Markdown (el **cortex**) que leen Claude
Code y OpenCode. Son **normas**, no un programa: normas cortas y claras para
que la IA razone sola. Todo es opcional y proporcional: trabajar sin proyectos
ni agentes es lo normal.

```
ia-cortex/
├── INSTRUCTIONS.md   ← se carga siempre: normas base (se actualiza con cada versión)
├── MY-RULES.md       ← se carga siempre: TUS normas sobre el cortex (nunca se toca)
├── INDEX.md          ← se carga siempre: una línea por área
├── GUIDE.md          ← solo se lee al escribir
├── topics/           ← conocimiento general
├── projects/         ← lo que solo importa en un proyecto
├── agents/           ← tu catálogo de agentes
├── backup-configs/   ← copias de configuración con fecha
└── scripts/          ← scripts, comando /ia-cortex, flujos, plantillas de agentes, manual
```

### Topics, projects y agents
| Parte | Qué va ahí | Ejemplo |
|---|---|---|
| `topics/` | Conocimiento general, útil fuera de cualquier proyecto | Dirección y recursos del NAS; cómo reiniciar el ERP |
| `projects/<nombre>/` | Lo que solo importa en un proyecto | Parche JS del AM/PM en el módulo de fichaje del ERP |
| `agents/` | Catálogo de agentes (un fichero por agente) | `reviewer-erp.md` |

**Qué va dónde:** al guardar, la IA clasifica **cada dato** (no la sesión
entera) con una pregunta: *"¿me serviría fuera de este proyecto?"*
Sí → topic; no → project. Te propone todo junto, cada línea con su destino; tú
confirmas o cambias. Si duda, pregunta.

- **Cada dato vive en un solo sitio.** Proyectos y topics se enlazan: el
  proyecto lleva `Related topics: topics/erp/INDEX.md` y el topic
  `Related projects: projects/erp-clock-in/`. Solo se leen si hacen falta.
- Un dato pasa de un proyecto a un topic solo si es claramente general, y con
  tu OK.
- Los **proyectos archivados** (`status: archived`) no se cargan ni salen en
  las listas.

### Índices por niveles
`INDEX.md` (cargado) → el INDEX.md de un área, de un proyecto o del catálogo →
la nota. Ningún índice pasa de 40 entradas (desde 30 la IA propone agrupar);
como mucho 2 niveles de carpetas bajo `topics/` y dentro de un proyecto. Cada
nota empieza con:
```
---
updated: 2026-12-12
status: verified        # verified | pending | obsolete
---
```
El INDEX.md de un proyecto usa `status: active | archived`.

### Qué se carga
Solo `INSTRUCTIONS.md`, `MY-RULES.md` e `INDEX.md`: unos 600 tokens por
sesión, tengas 10 notas o 600. `check.sh` lo estima; `/context` en Claude Code
da la cifra exacta. Dentro de un proyecto se carga también su INDEX.md (a
través del `CLAUDE.md` del proyecto).

### Idioma del contenido
La IA **guarda** el contenido en inglés por defecto (`CONTENT_LANG=en`) y
siempre te **responde** en tu idioma. El inglés gasta menos tokens y lo lee
cualquiera.

## 2. Instalar, actualizar, desinstalar

```bash
git clone https://github.com/xoseng/ia-cortex.git && cd ia-cortex
./install.sh            # o --lang es; --dry-run solo enseña el plan
```
El instalador enseña un **plan** y no cambia nada hasta que digas que sí.
Nunca usa `sudo` y hace copia de cada fichero de configuración antes de
tocarlo. Añade un bloque entre `<!-- ia-cortex:inicio -->` y
`<!-- ia-cortex:fin -->` a `~/.claude/CLAUDE.md`, los ficheros del cortex a
`"instructions"` en `~/.config/opencode/opencode.json`, y el comando
`/ia-cortex` a los dos.

**Actualizar:** `/ia-cortex version` enseña la versión instalada y la última
publicada (sin descargar nada). `/ia-cortex update`, o en una terminal:
```bash
<cortex>/scripts/update.sh update
```
Descarga solo la última **etiqueta** (nunca `main`) a una carpeta temporal,
enseña *de → a* y el CHANGELOG, lanza el `install.sh` nuevo (con su plan y su
OK) y borra la carpeta temporal aunque algo falle.

**Desde la 2.x:** el instalador crea vacías las carpetas `projects/` y
`agents/`. Tus notas, `INDEX.md` y `MY-RULES.md` no se tocan.

**Desinstalar:** `<cortex>/scripts/uninstall.sh`. Quita solo lo que añadió
ia-cortex (con copias), incluidos los agentes globales que generó. Avisa del
trabajo sin commit o sin subir. **La carpeta del cortex nunca se borra.**

## 3. El comando `/ia-cortex`

Escríbelo en Claude Code u OpenCode. También vale en castellano (entre
paréntesis). Y también puedes pedirlo con tus palabras. **Nada cambia hasta
que veas el cambio y digas OK.**

| Comando | Qué hace |
|---|---|
| `/ia-cortex` / `help` (ayuda) | Ayuda corta |
| `/ia-cortex manual` | Cómo abrir este manual |
| **Topics** (temas) | |
| `topics [área]` | Árbol de áreas y notas, con estado y fecha (solo lectura) |
| `topics show homelab/nas` (ver) | Ver una nota (por ruta o número) |
| `topics add <texto>` (añadir) | Guardar algo; la IA propone el destino |
| `topics add homelab/nas <texto>` | Guardarlo directo en esa nota o área (`homelab/`) |
| `topics edit 3 <cambio>` (editar) | Editar una nota (antes/después) |
| `topics mv 3 study` (mover) | Mover una nota o área (`git mv`, índices al día) |
| `topics rm 3` (borrar) | Borrar una nota (se recupera con git) |
| **Proyectos** (proyectos) | |
| `init project [nombre]` (iniciar proyecto) | Empezar un proyecto, pregunta a pregunta |
| `projects` | Proyectos activos (solo lectura) |
| `projects show tienda` (ver) | Ver el INDEX.md de un proyecto |
| `projects archive tienda` (archivar) / `unarchive` | Archivar o recuperar un proyecto |
| `projects archived` (archivados) | Lista de proyectos archivados |
| **Agentes** (agentes) | |
| `agents list` | Catálogo, plantillas base y agentes instalados |
| `agents add reviewer-erp` | Agente nuevo desde una plantilla u otro agente |
| `agents install reviewer-erp` | Instalarlo en el proyecto actual (`--global` si lo pides) |
| `agents rm reviewer-erp` | Quitar las copias generadas y/o el agente |
| **Normas** (normas) | |
| `rules` | Todas las normas, numeradas (M = MY-RULES.md, G = CLAUDE.md), con avisos de choques |
| `rules add <texto>` | Añadir una norma (MY-RULES.md; `--pc` = solo este equipo) |
| `rules edit M2 <cambio>` / `rules rm G3` | Editar / borrar una norma |
| **Otros** | |
| `sync` | Sincronizar con GitHub; ayuda con los conflictos |
| `check` | Estado del cortex, explicado |
| `repair` (reparar) | Arreglar notas huérfanas, líneas de índice que faltan y referencias rotas |
| `export <topic\|project>` (exportar) | Empaquetar algo para compartirlo |
| `import <ruta>` (importar) | Meter un paquete que alguien exportó |
| `version` / `update` (actualizar) | Ver / instalar la última versión |

## 4. Scripts

Todos en `<cortex>/scripts/`, todos aceptan `--lang es|en`. Ninguno cambia
nada sin enseñar un plan y esperar OK.

| Script | Uso |
|---|---|
| `install.sh [--dry-run]` | Instalar, reinstalar, migrar (también tras `update`) |
| `uninstall.sh [--dry-run]` | Desconectar ia-cortex (el cortex se queda) |
| `check.sh [cortex]` | Estado del cortex. Solo lee, sin red. Sale con 1 si hay errores |
| `sync.sh [cortex]` | Commit (con OK), `pull --rebase`, `push` |
| `update.sh version\|update` | Última versión / actualizar desde su etiqueta |
| `agents.sh list\|check\|install\|rm` | Agentes (sección 6) |
| `scan.sh <carpeta>` | Secretos y datos sensibles antes de compartir. Solo lee |
| `manual.sh [--web]` | Este manual |

## 5. Flujos típicos

**Cada día:** `/ia-cortex sync` al empezar y al terminar en cada equipo.
Pregunta con normalidad; la IA busca en el cortex y te ofrece guardar lo que
aprende.

**Empezar un proyecto:** abre Claude Code en la carpeta de arriba y escribe
`/ia-cortex init project`. La IA pregunta de una en una, cada pregunta con una
propuesta: nombre y ruta (por defecto `<carpeta actual>/<nombre>`), qué es,
topics relacionados, tipo, producción, stack y pruebas, agentes (proporcional:
pequeño → ninguno; mediano → implementador + reviewer; grande o con
producción → + tester; con modelo y esfuerzo), plantilla de cada agente y
normas propias. Después enseña un resumen y espera OK. Crea
`projects/<nombre>/INDEX.md`, un `CLAUDE.md` en la carpeta del proyecto que
apunta **solo** a ese INDEX.md (y un `AGENTS.md` si usas OpenCode), e instala
los agentes elegidos en el proyecto. También puedes darle todas las respuestas
de golpe o crearlo a mano.

**Compartir con un compañero:** `/ia-cortex export projects/tienda`. La IA
propone qué llevar (notas, topics relacionados, agentes), pasa `scan.sh`,
avisa de IPs internas, rutas o nombres, y crea una carpeta (o zip) con un
`IMPORT.md`. Tu compañero hace `/ia-cortex import <ruta>`: comprueba la
versión, enseña el plan con los choques (juntar / renombrar / saltar), importa
con OK y lanza `repair`. Cada uno tiene su cortex; `repair` arregla las
referencias.

**Otro equipo:** clona el repo privado de tu cortex y ejecuta
`scripts/install.sh` desde él.

**Actualizar:** `/ia-cortex version` y después `! <cortex>/scripts/update.sh update`.

## 6. Agentes

Los agentes son ficheros Markdown: edítalos a mano o pide "hazme otro a partir
de este". No hace falta ningún proyecto.

- **Plantillas base** (`scripts/agent-templates/`, se actualizan con cada
  versión, no las edites): `implementer`, `reviewer` (solo lectura), `tester`
  (solo ficheros de pruebas) y `orchestrator`.
- **El orquestador es la sesión principal:** habla contigo, planifica, reparte
  tareas y revisa los resultados. Los subagentes no hablan contigo, no lanzan
  otros agentes y nunca escriben en el cortex: dan sus puntos "To store" y el
  orquestador te los propone.
- **Catálogo:** `agents/<nombre>.md` (una línea cada uno en `agents/INDEX.md`).
  Solo para un proyecto: `projects/<nombre>/agents/`.
- **Se instalan donde se usan:** `agents.sh install <nombre> --project
  <carpeta>` escribe `.claude/agents/<nombre>.md` y
  `.opencode/agents/<nombre>.md` en ese proyecto. `--global` escribe en
  `~/.claude/agents/` y `~/.config/opencode/agents/`, pero entonces Claude
  carga la descripción de cada agente global en cada sesión. Solo escribe
  ficheros de agente, nunca ningún ajuste.
- En Claude el orquestador no se genera: el INDEX.md del proyecto dice
  "Orchestrator: follow `<su fichero>`". En OpenCode es un agente `primary`.
- Los ficheros generados llevan un marcador `<!-- ia-cortex:agent v… -->`:
  tus agentes propios nunca se pisan ni se borran. Edita el fichero del cortex
  y vuelve a instalarlo.

Fichero neutro (todos los valores entre comillas dobles):
```
---
name: "reviewer-erp"
description: "Reviews ERP changes for bugs and rule breaks. Read-only."
role: "subagent"                 # subagent | primary
base: "reviewer"
claude-model: "sonnet"           # sonnet | opus | haiku | fable | inherit | claude-...
claude-effort: "medium"          # low | medium | high | xhigh | max
claude-tools: "Read, Grep, Glob, Bash"
opencode-model: "anthropic/claude-sonnet-5-5#high"
opencode-edit: "deny"            # allow | ask | deny
opencode-shell: "ask"
opencode-shell-allow: "git diff*, git log*"
---
Instrucciones del agente...
```
(Los comentarios `#` de arriba solo explican: los ficheros reales no llevan
comentarios.) Valor vacío = lo que use la IA por defecto. `agents.sh check` y
`check.sh` lo validan.

## 7. Configuración

`~/.config/ia-cortex/config` (de cada equipo, la crea el instalador):

| Clave | Por defecto | Qué es |
|---|---|---|
| `CORTEX_DIR` | `~/ia-cortex` | Ruta del cortex |
| `VERSION` | — | Versión instalada |
| `CONTENT_LANG` | `en` | Idioma del contenido guardado (y del título del bloque de CLAUDE.md) |
| `RULES_TARGET` | `my-rules` | Dónde escribe `rules add`: `my-rules` o `claude` |
| `BACKUP_MAX_MB` | `50` | Límite de tamaño de `backup-configs/` |
| `SYNC_BACKUPS` | `no` | Si `backup-configs/` va a git |
| `REPO_URL` | el repo oficial | Dónde busca `update` las etiquetas |

Después de cambiar `CONTENT_LANG`, vuelve a ejecutar `install.sh`.

## 8. Avisos de `check` y cómo arreglarlos

✗ = error (código de salida 1), ! = aviso. "Instalador" = `scripts/install.sh`.

| Mensaje | Arreglo |
|---|---|
| ✗ no existe la config / no tiene CORTEX_DIR | Ejecuta el instalador |
| ✗ no existe la carpeta del cortex | Se ha movido o borrado: recupérala o ejecuta el instalador con la ruta nueva |
| ✗ Falta INSTRUCTIONS.md, GUIDE.md… / la carpeta topics/ | Ejecuta el instalador (los vuelve a crear; las notas se conservan) |
| ! Falta la carpeta projects/ o agents/ | Ejecuta el instalador (las crea vacías) |
| ✗ Nombre antiguo en castellano | Ejecuta el instalador: migra con `git mv` |
| ! Versión instalada / INSTRUCTIONS.md / GUIDE.md de otra versión | Ejecuta el instalador de la versión que quieras |
| ! CONTENT_LANG no coincide con INSTRUCTIONS.md | Ejecuta el instalador para aplicarlo |
| ! RULES_TARGET no es válido | Pon `my-rules` o `claude` en la config |
| ✗ falta CLAUDE.md / no tiene el bloque ia-cortex / apunta a otra ruta | Ejecuta el instalador |
| ✗ Marcadores rotos | Arregla a mano las líneas `<!-- ia-cortex:inicio/fin -->` y ejecuta el instalador |
| ✗ opencode.json no existe / no es válido / sin las rutas del cortex | Ejecuta el instalador; con `opencode.jsonc` añade las rutas a mano |
| ! falta el comando /ia-cortex / es de otra versión / no es de ia-cortex | Ejecuta el instalador (un fichero ajeno nunca se pisa) |
| ✗ índice de más de 40 entradas · ! de más de 30 | Agrupa en áreas o subáreas (`topics mv`) |
| ✗ un índice enlaza a algo que no existe | `/ia-cortex repair` |
| ✗ Carpeta sin INDEX.md · ✗ Falta projects/INDEX.md | `/ia-cortex repair` |
| ! INDEX.md no enlazado desde el índice de arriba / desde INDEX.md | `/ia-cortex repair` |
| ! Fichero sin entrada en ningún índice | `/ia-cortex repair` |
| ! Referencia rota en X: Y | `/ia-cortex repair` (quitarla, dejarla o apuntarla a otra) |
| ! Más de N niveles de carpetas | Aplana con `topics mv` |
| ! ficheros con espacios o mayúsculas | Renombra a minúsculas-con-guiones (`topics mv`) |
| ! Nota sin cabecera / status no válido | `topics edit` la añade o la arregla |
| ! Nota marcada como obsoleta | Bórrala (`topics rm`) o actualízala |
| ! proyecto: sin cabecera / status no válido / activo en ARCHIVED.md / archivado en INDEX.md | `projects archive` o `unarchive`, o arregla su cabecera |
| ✗ Agente: … | Arregla la cabecera del agente (sección 6) y pasa `agents.sh check` |
| ! agente generado desde un fichero que ya no existe | `agents.sh rm <nombre> --global` |
| ! carga fija de más de 2000 tokens | Acorta MY-RULES.md o el índice raíz |
| ! no usa git / sin remoto / sin upstream | Ejecuta el instalador y activa git; `git push -u origin main` |
| ! cambios sin commit / commits sin subir / sin bajar | `/ia-cortex sync` |
| ✗/! hook pre-push que falta, no ejecutable, ajeno o antiguo | Ejecuta el instalador y responde sí a git |
| ✗ core.hooksPath configurado | Quítalo (`git config --unset core.hooksPath`) o llama al hook desde tus hooks |
| ! gitleaks no instalado | Opcional: instala gitleaks para una revisión completa |
| ✗ backup-configs/ en git aunque elegiste no subirlo | Ejecuta el instalador |
| ! backup-configs/ por encima del límite | Sube `BACKUP_MAX_MB` |

## 9. Seguridad

- `.git/hooks/pre-push` revisa secretos en cada push (con gitleaks si está
  instalado; si no, patrones básicos). Si el commit remoto no está en este
  equipo, revisa todo el historial. Falso positivo: `git push --no-verify`.
- `backup-configs/` se queda en local salvo que elijas otra cosa.
- Nunca se guardan ni se copian: contraseñas, tokens, claves,
  `~/.claude/.credentials.json`, `~/.claude.json`, claves SSH, conversaciones.
- Antes de compartir nada: `scan.sh` (export lo hace por ti).
- Datos de empresa (IPs internas, servidores): consulta la política de tu
  empresa antes de sincronizarlos con una cuenta personal o compartirlos.
