# ia-cortex

**Memoria compartida y local en Markdown para tus agentes de IA (Claude Code y OpenCode).**

🇬🇧 [Read in English](README.md)

Tu agente lo olvida todo entre sesiones. ia-cortex le da una memoria que es
tuya: ficheros Markdown normales en una carpeta de tu disco, sincronizados si
quieres con un repo Git privado. El agente consulta antes de preguntarte, te
propone guardar lo que aprende y nunca escribe nada sin tu OK.

- **Tuya y portable:** Markdown normal, sin base de datos ni servicios. Se lee y
  se edita a mano. Vale para cualquier agente que sepa leer ficheros.
- **Gasta pocos tokens:** unos **570 tokens** por sesión, tengas 10 notas o 600.
  El detalle solo se lee cuando hace falta.
- **Segura por diseño:** enseña un plan y espera tu OK, copia cada fichero de
  configuración antes de tocarlo, nunca usa `sudo` y bloquea los push con
  secretos.
- **Pensada para años:** notas agrupadas en áreas con su propio índice,
  comprobación de estado (`check.sh`), actualizaciones con versión y
  sincronización entre equipos.

---

## Índice
1. [Cómo funciona](#cómo-funciona)
2. [Requisitos](#requisitos)
3. [Instalación](#instalación)
4. [Uso diario: el comando `/ia-cortex`](#uso-diario-el-comando-ia-cortex)
5. [Idioma del contenido](#idioma-del-contenido)
6. [Varios equipos](#varios-equipos)
7. [Seguridad](#seguridad)
8. [Configuración](#configuración)
9. [Actualizar (y venir de la v1)](#actualizar-y-venir-de-la-v1)
10. [Desinstalar](#desinstalar)
11. [Limitaciones y preguntas frecuentes](#limitaciones-y-preguntas-frecuentes)
12. [Licencia](#licencia)

---

## Cómo funciona

Dos niveles: lo que el agente carga **siempre** es muy pequeño; el resto se lee
**bajo demanda**.

```
ia-cortex/
├── INSTRUCTIONS.md   ← siempre: cómo usar el cortex (corto, en inglés)
├── MY-RULES.md       ← siempre: TUS normas sobre el cortex (se sincroniza)
├── INDEX.md          ← siempre: una línea por ÁREA
├── GUIDE.md          ← solo al escribir: formato y organización
├── topics/           ← tus notas, agrupadas por áreas
│   ├── homelab/
│   │   ├── INDEX.md  ← una línea por nota del área
│   │   ├── nas.md
│   │   └── router.md
│   ├── study/
│   │   ├── INDEX.md
│   │   └── kubernetes/ ← subárea (máximo 2 niveles)
│   └── media-server.md ← nota suelta
├── backup-configs/   ← copias fechadas de la configuración de tus agentes
└── scripts/          ← install.sh, uninstall.sh, check.sh, sync.sh, ia-cortex.md
```

**Para buscar algo:** `INDEX.md` (ya cargado) → `INDEX.md` del área → la nota.
Si los índices no bastan, el agente busca por palabras en `topics/`.

**Por qué escala:** el límite de 40 entradas es **por índice**, no del cortex.
El índice principal lista áreas, así que 40 áreas × 40 notas = 1.600 notas con
índices pequeños (más con subáreas). El coste por sesión no crece con el número
de notas.

**Cada nota empieza con una cabecera pequeña:**
```
---
updated: 2026-12-07
status: verified        # verified | pending | obsolete
---
```
El agente la actualiza al editar, no usa las notas `obsolete` y te propone
borrarlas, y `/ia-cortex topics` marca las que llevan 6 meses sin revisar. Si un
dato cambia, el agente corrige la línea antigua en vez de acumular "ahora es…":
el valor antiguo queda en el historial de Git.

## Requisitos

- **Linux** con `bash` 4 o superior (desarrollado y probado en Arch Linux; usa
  herramientas GNU).
- **Claude Code** y/u **OpenCode**.
- `git` (recomendado: historial, sincronización y hook de secretos).
- `jq` (recomendado: necesario para editar `opencode.json` automáticamente).
- Opcionales: `gh` (para crear el repo privado en GitHub) y `gitleaks` (revisión
  completa de secretos). En Arch: `sudo pacman -S git jq github-cli gitleaks`.

## Instalación

```bash
git clone https://github.com/xoseng/ia-cortex.git
cd ia-cortex
./install.sh            # o: ./install.sh --lang en
./install.sh --dry-run  # solo enseña el plan, no cambia nada
```

El instalador pregunta la ruta del cortex (por defecto `~/ia-cortex`),
enseña un **plan** y no hace nada hasta que respondes que sí. Después:

1. Crea la estructura del cortex (nunca pisa tus notas).
2. Copia tu configuración actual de Claude y OpenCode en `backup-configs/`.
3. Añade a `~/.claude/CLAUDE.md` un bloque (entre `<!-- ia-cortex:inicio -->` y
   `<!-- ia-cortex:fin -->`) que importa `INSTRUCTIONS.md`, `MY-RULES.md` e
   `INDEX.md`. El resto del fichero no se toca.
4. Añade esos tres ficheros a `"instructions"` en
   `~/.config/opencode/opencode.json` (con `opencode.jsonc` o sin `jq` te dice
   qué líneas añadir a mano).
5. Instala el comando `/ia-cortex` en los dos agentes y copia los scripts a
   `scripts/` dentro del cortex.
6. Opcional: Git con un hook que revisa secretos antes de cada push, y un repo
   **privado** en GitHub.

**Comprobar que funciona:** en Claude Code ejecuta `/context` (deben salir los
tres ficheros en *Memory files*) y `/ia-cortex help`. O ejecuta `scripts/check.sh`.

> **¿Dónde van mis normas?**
> - `~/.claude/CLAUDE.md`: normas generales **de este equipo** (hardware, cómo
>   te gusta trabajar…). No se sincroniza.
> - `MY-RULES.md`: normas **sobre el cortex**, en **todos** tus equipos (se
>   sincroniza).

## Uso diario: el comando `/ia-cortex`

| Comando | Qué hace |
|---|---|
| `/ia-cortex` o `/ia-cortex help` | Ayuda fija (no gasta tokens) |
| `/ia-cortex temas` | Árbol de áreas y notas con estado y fecha (solo lectura) |
| `/ia-cortex temas homelab` | Solo un área |
| `/ia-cortex temas ver homelab/nas` | Ver una nota (por ruta o por su número) |
| `/ia-cortex temas add <texto>` | Guardar algo nuevo (te propone el área) |
| `/ia-cortex temas add homelab/nas <texto>` | Guardarlo directamente en esa área/nota |
| `/ia-cortex temas edit 3 <cambio>` | Editar una nota (antes/después, espera tu OK) |
| `/ia-cortex temas mv 3 study` | Mover una nota o un área (`git mv`, actualiza índices) |
| `/ia-cortex temas rm 3` | Borrar una nota (se puede recuperar de Git) |
| `/ia-cortex normas` | Todas las normas numeradas (M = MY-RULES.md, G = CLAUDE.md) y avisos de choques |
| `/ia-cortex normas add <texto>` | Añadir una norma (por defecto a MY-RULES.md; `--pc` = solo este equipo) |
| `/ia-cortex normas edit M2 <cambio>` / `normas rm G3` | Editar / borrar una norma |
| `/ia-cortex sync` | Sincronizar con GitHub; te ayuda con los conflictos |
| `/ia-cortex check` | Estado del cortex, explicado |

También valen en inglés: `topics`, `rules`, `show`.

**No hace falta el comando.** "¿Qué tengo del NAS?", "añade a la nota del NAS el
horario de copias", "¿qué normas tengo?": el agente sigue el mismo flujo. No se escribe
nada hasta que te enseña el cambio y dices OK.

## Idioma del contenido

Todo lo que el agente **guarda** (notas, líneas de índice, `MY-RULES.md`) se
escribe **en inglés por defecto**, aunque le hables en castellano. Te
**responde** siempre en tu idioma. El motivo: el inglés gasta menos tokens (en
una prueba publicada, el mismo texto costaba en Claude un 45 % más en
castellano) y cualquiera puede leer tus notas.

Para guardar en otro idioma, cambia `CONTENT_LANG` en
`~/.config/ia-cortex/config` (por ejemplo `CONTENT_LANG=es`) y vuelve a ejecutar
`install.sh`. `check.sh` avisa si la configuración y `INSTRUCTIONS.md` no
coinciden.

## Varios equipos

1. En el primer equipo, activa Git y crea el repo privado al instalar.
2. En otro equipo, clona **tu repo privado** en la ruta que quieras y ejecuta
   `scripts/install.sh` desde él.
3. Ejecuta **`/ia-cortex sync`** (o `scripts/sync.sh`) **al empezar y al
   terminar** de trabajar. Hace commit de lo pendiente (preguntando antes), baja
   con `rebase` y sube.

Si hay un **conflicto** (el mismo fichero cambiado en dos equipos), **se para**
y no toca nada más. `/ia-cortex sync` te enseña las dos versiones, te propone
cómo juntarlas y espera tu OK. También puedes deshacer con
`git -C <cortex> rebase --abort`.

`~/.claude/CLAUDE.md` es de cada equipo y no se sincroniza.

## Seguridad

- **Hook de secretos:** cada push (tuyo o del agente) pasa por
  `.git/hooks/pre-push`. Si tienes `gitleaks`, lo usa; si no, una búsqueda
  básica de patrones (claves privadas, tokens de GitHub, Anthropic o AWS,
  `password=…`). Si encuentra algo, bloquea el push. **No es una garantía.**
  Falso positivo: `git push --no-verify`.
- **Los backups se quedan en local por defecto:** `backup-configs/` no se sube
  salvo que lo elijas (la configuración puede llevar claves).
- **Nunca se copian:** `~/.claude/.credentials.json`, `~/.claude.json`, las
  conversaciones, claves SSH ni ficheros de credenciales.
- El repo de GitHub se crea siempre **privado**.
- **Datos de empresa:** las IPs internas y los datos de servidores son
  sensibles. Revisa la política de tu empresa antes de sincronizarlos con una
  cuenta personal.

## Configuración

`~/.config/ia-cortex/config` (lo crea el instalador):

| Clave | Por defecto | Para qué sirve |
|---|---|---|
| `CORTEX_DIR` | `~/ia-cortex` | Ruta del cortex |
| `VERSION` | — | Versión instalada |
| `CONTENT_LANG` | `en` | Idioma del contenido guardado |
| `RULES_TARGET` | `my-rules` | Dónde escribe `normas add`: `my-rules` o `claude` |
| `BACKUP_MAX_MB` | `50` | Límite de tamaño de `backup-configs/` |
| `SYNC_BACKUPS` | `no` | Si `backup-configs/` se sube a Git |

**Backups:** un fichero solo se copia si ha cambiado desde su última copia (si
no ha cambiado, la copia anterior pasa a la fecha nueva). Si se supera
`BACKUP_MAX_MB`, se borran primero las copias más antiguas, **nunca la última
copia de cada fichero**.

**Comprobación:** `scripts/check.sh` (solo lectura, sin red) informa con ✓ / ! / ✗
de la configuración, los ficheros y versiones del cortex, el bloque de Claude,
las rutas de OpenCode, el comando, cada índice (tamaño, enlaces rotos, notas sin
indexar, niveles, nombres), las cabeceras de las notas, los tokens estimados por
sesión, el estado de Git, el hook de secretos y los backups. Termina con código
1 si hay errores.

Todos los scripts aceptan `--lang es|en` (por defecto, el idioma del sistema).

## Actualizar (y venir de la v1)

Baja la versión nueva y ejecuta `install.sh`. El plan muestra `2.0.0 -> 2.1.0` (y
avisa si instalas una versión **más antigua**). `INSTRUCTIONS.md` y `GUIDE.md`
se regeneran (la copia anterior queda en `backup-configs/ia-cortex/`).
`MY-RULES.md` y tus notas no se tocan nunca.

**Si vienes de la v1 (nombres en castellano):** el instalador migra solo, con tu
OK, usando `git mv` para conservar el historial:

| v1 | v2 |
|---|---|
| `INSTRUCCIONES.md` | `INSTRUCTIONS.md` + `GUIDE.md` (con copia del antiguo) |
| `INDICE.md`, `temas/` | `INDEX.md`, `topics/` (enlaces del índice actualizados) |
| `MIS-NORMAS.md` | `MY-RULES.md` |
| `instalar-ia-cortex.sh`… | `install.sh`, `uninstall.sh`, `check.sh`, `sync.sh` |

## Desinstalar

```bash
<cortex>/scripts/uninstall.sh
```
Quita solo lo que añadió ia-cortex (el bloque de `CLAUDE.md`, las rutas de
OpenCode, el comando `/ia-cortex` y `~/.config/ia-cortex`), con copia de cada
fichero. **La carpeta del cortex y tus notas no se borran nunca.** Para volver a
conectarlo, ejecuta otra vez `install.sh`.

## Limitaciones y preguntas frecuentes

- **El agente sigue las normas, pero nada le obliga.** `check.sh` detecta la
  mayoría de los despistes (notas sin indexar, sin cabecera, índices demasiado
  grandes).
- **Solo Linux** de momento (`sed`, `find` y `awk` de GNU).
- `opencode.jsonc` (con comentarios) no se edita automáticamente.
- **Los chats de Claude.ai (web o app) no usan el cortex:** es para Claude Code
  (terminal y extensiones de IDE) y OpenCode.
- **¿Sustituye a la memoria automática de Claude Code?** No, conviven: el cortex
  es la fuente de verdad y la memoria propia del agente sirve para la sesión o
  el proyecto actual.
- **¿Cuántos tokens gasta?** Unos 570 por sesión (estimación aproximada de
  `check.sh`; el dato exacto lo da `/context` en Claude Code).

## Tests

```bash
tests/run.sh          # todos (unos 15 s)
tests/run.sh sync     # solo los que contienen "sync" en el nombre
```
Cada prueba usa un `HOME` temporal, así que nunca toca tu configuración real.
Cubre datos personales, coherencia de versiones, ruta por defecto, instalación, reinstalación, `--dry-run`, rutas especiales, marcadores
rotos, casos raros de OpenCode, migración desde la v1, aviso de versión más
antigua, Git y hook de secretos, GitHub sin sesión, backups, sync con
conflictos, comprobación de índices, idiomas y desinstalación (117
comprobaciones). Ejecútalo antes de publicar una versión nueva.

**Sin datos personales en el repo:** los tests fallan si en los ficheros
publicados aparece una IP privada (`192.168.x.x`, `10.x.x.x`, `172.16-31.x.x`);
en los ejemplos usa direcciones de documentación (`192.0.2.x`). Además, puedes
poner tus propias palabras (nombre de la empresa, nombres de equipos, rutas),
una por línea, en `tests/personal-strings.txt`: los tests fallarán si aparece
alguna. Ese fichero está en el `.gitignore`, así que la lista nunca se publica.

## Licencia

Copyright (C) 2026 Xosé Brais Noya García ([@xoseng](https://github.com/xoseng)).

Publicado bajo la [GNU General Public License v3.0 o posterior](LICENSE). Puedes
usarlo, estudiarlo, compartirlo y modificarlo libremente. Si distribuyes una
versión modificada, tiene que seguir siendo GPL v3 e ir acompañada de su código
fuente.
