#!/usr/bin/env bash
# ia-cortex - Shared Markdown memory for AI coding agents
# Copyright (C) 2026 Xosé Brais Noya García (@xoseng)
# Licensed under the GNU General Public License v3.0 or later.
# See the LICENSE file or <https://www.gnu.org/licenses/>.
# =============================================================================
#  install.sh
#  Creates (or updates) ia-cortex: a shared Markdown memory for
#  Claude Code and OpenCode, with backups of each AI's config.
#  Crea (o actualiza) ia-cortex: una memoria compartida en Markdown para
#  Claude Code y OpenCode, con copias de la configuración de cada IA.
#
#  - Can be run several times: it never overwrites existing notes and it
#    updates the references if you change the path.
#    Se puede ejecutar varias veces: no pisa notas existentes y actualiza
#    las referencias si cambias la ruta.
#  - No sudo: it only touches files in your user account.
#    No usa sudo y solo toca ficheros de tu usuario.
#  - Before changing anything it shows you the plan and waits for your OK.
#    Antes de cambiar nada te enseña el plan y espera tu OK.
# =============================================================================
set -euo pipefail

# --- message language / idioma de los mensajes ------------------------------------
# --lang es|en, or the system language ($LANG)
# --lang es|en, o el idioma del sistema ($LANG)
IDIOMA=en
case "${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}" in es*) IDIOMA=es ;; esac
case "${1:-}" in
  --lang)   IDIOMA="${2:-en}"; shift; shift || true ;;
  --lang=*) IDIOMA="${1#--lang=}"; shift ;;
esac
[[ $IDIOMA == es ]] || IDIOMA=en
DRY_RUN=no
for a in "$@"; do [[ $a == --dry-run ]] && DRY_RUN=si; done
t() { if [[ $IDIOMA == es ]]; then printf '%s' "$1"; else printf '%s' "$2"; fi; }
siono() { if [[ $1 == si ]]; then t si yes; else printf no; fi; }

VERSION="3.0.0"
RUTA_DEFECTO="$HOME/ia-cortex"
CONF_DIR="$HOME/.config/ia-cortex"
CONF_FILE="$CONF_DIR/config"
FECHA="$(date +%Y-%m-%d_%H%M%S)"

CLAUDE_DIR="$HOME/.claude"
CLAUDE_MD="$CLAUDE_DIR/CLAUDE.md"
OPENCODE_DIR="$HOME/.config/opencode"
OPENCODE_JSON="$OPENCODE_DIR/opencode.json"
OPENCODE_JSONC="$OPENCODE_DIR/opencode.jsonc"

MARCA_INI="<!-- ia-cortex:inicio -->"
MARCA_FIN="<!-- ia-cortex:fin -->"

# --- utilities / utilidades -------------------------------------------------------
c_ok()   { printf '\e[32m%s\e[0m\n' "$*"; }
c_info() { printf '\e[36m%s\e[0m\n' "$*"; }
c_warn() { printf '\e[33m%s\e[0m\n' "$*"; }
c_err()  { printf '\e[31m%s\e[0m\n' "$*" >&2; }

preguntar_sn() {   # preguntar_sn "text/texto" [S|N]  -> 0 = yes/sí
  local def="${2:-N}" r
  local op="[s/N]"; [[ $def == S ]] && op="[S/n]"
  [[ $IDIOMA == en ]] && op="${op//s/y}"
  read -r -p "$1 $op " r || true
  r="${r:-$def}"
  [[ $r =~ ^[sSyY]$ ]]
}

validar_marcadores() {   # 0 = no block / sin bloque, 1 = valid block / bloque correcto, exits if broken / sale si está roto
  local f="$1" ni nf li lf
  ni=$(grep -cxF "$MARCA_INI" "$f" || true)
  nf=$(grep -cxF "$MARCA_FIN" "$f" || true)
  (( ni == 0 && nf == 0 )) && return 0
  if (( ni == 1 && nf == 1 )); then
    li=$(grep -nxF "$MARCA_INI" "$f" | cut -d: -f1)
    lf=$(grep -nxF "$MARCA_FIN" "$f" | cut -d: -f1)
    (( li < lf )) && return 1
  fi
  c_err "$(t "Los marcadores ia-cortex de $f estan rotos (faltan, duplicados o desordenados):" "The ia-cortex markers in $f are broken (missing, duplicated or out of order):")"
  grep -nF -e "$MARCA_INI" -e "$MARCA_FIN" "$f" >&2 || true
  c_err "$(t "Arreglalo a mano y vuelve a ejecutar. No se ha cambiado nada." "Fix it by hand and run again. Nothing was changed.")"
  exit 1
}

# --- 0. initial notice / aviso inicial --------------------------------------------
if [[ $IDIOMA == es ]]; then cat <<'EOF'
==============================================================================
 ia-cortex: memoria compartida para tus IAs (Claude Code, OpenCode)
==============================================================================
 Normas GENERALES de este equipo (valen para todo, no solo el cortex):
     ~/.claude/CLAUDE.md          (no se sincroniza: es propio de cada PC)
 Ejemplo:
     ## Normas
     - Antes de responder, revisar que no hay conflicto con estas normas.
     - Si hay dudas, preguntar. No dar nada por sentado; si se supone algo, avisar.
     - Antes de modificar cualquier cosa, ensenar que se va a hacer y esperar mi OK.

 Normas sobre el cortex, en todos tus equipos:  MY-RULES.md  (va a git)
 Lo que la IA APRENDE (equipos, red, errores resueltos...): topics/ del cortex.
 Opciones: --lang es|en (idioma de estos mensajes), --dry-run (solo ver el plan)
==============================================================================
EOF
else cat <<'EOF'
==============================================================================
 ia-cortex: shared memory for your AIs (Claude Code, OpenCode)
==============================================================================
 GENERAL rules for this machine (apply to everything, not just the cortex):
     ~/.claude/CLAUDE.md          (not synced: specific to each PC)
 Example:
     ## Rules
     - Before answering, check there is no conflict with these rules.
     - If in doubt, ask. Do not assume anything; if you assume, say so.
     - Before changing anything, show what will be done and wait for my OK.

 Rules about the cortex, on all your machines:  MY-RULES.md  (goes to git)
 What the AI LEARNS (machines, network, solved problems...): the cortex topics/.
 Options: --lang es|en (language of these messages), --dry-run (show the plan only)
==============================================================================
EOF
fi

# --- 1. path / ruta ---------------------------------------------------------------
RUTA_ANTERIOR=""
[[ -f $CONF_FILE ]] && RUTA_ANTERIOR="$(sed -n 's/^CORTEX_DIR=//p' "$CONF_FILE")"
DEF="${RUTA_ANTERIOR:-$RUTA_DEFECTO}"
read -r -p "$(t "Ruta de ia-cortex [$DEF]: " "ia-cortex path [$DEF]: ")" CORTEX || true
CORTEX="${CORTEX:-$DEF}"
CORTEX="${CORTEX/#\~/$HOME}"
CORTEX="${CORTEX%/}"
[[ $CORTEX == /* ]] || { c_err "$(t "La ruta tiene que ser absoluta." "The path must be absolute.")"; exit 1; }
if [[ $CORTEX == *\\* || $CORTEX == *$'\n'* ]]; then
  c_err "$(t "La ruta no puede contener '\\' ni saltos de linea." "The path cannot contain '\\' or line breaks.")"; exit 1
fi
# Claude needs spaces escaped with '\' in @imports
# Claude necesita los espacios escapados con '\' en los @imports
CORTEX_CLAUDE="${CORTEX// /\\ }"

# --- 2. detection / detección -----------------------------------------------------
HAY_CLAUDE=no;   { command -v claude   >/dev/null || [[ -d $CLAUDE_DIR   ]]; } && HAY_CLAUDE=si
HAY_OPENCODE=no; { command -v opencode >/dev/null || [[ -d $OPENCODE_DIR ]]; } && HAY_OPENCODE=si
HAY_JQ=no;       command -v jq >/dev/null && HAY_JQ=si

# Claude markers: validated before showing the plan
# marcadores de Claude: se validan antes de enseñar el plan
BLOQUE_EXISTE=0
if [[ $HAY_CLAUDE == si && -f $CLAUDE_MD ]]; then
  validar_marcadores "$CLAUDE_MD" && BLOQUE_EXISTE=0 || BLOQUE_EXISTE=1
fi

# OpenCode: can opencode.json be edited safely?
# OpenCode: ¿se puede editar opencode.json con seguridad?
OC_EDITABLE=si; OC_MOTIVO=""
if [[ $HAY_OPENCODE == si ]]; then
  if   [[ -f $OPENCODE_JSONC ]]; then OC_EDITABLE=no; OC_MOTIVO="tienes opencode.jsonc (con comentarios)"
  elif [[ $HAY_JQ == no ]];        then OC_EDITABLE=no; OC_MOTIVO="falta jq (sudo pacman -S jq)"
  elif [[ -f $OPENCODE_JSON ]]; then
    if ! jq empty "$OPENCODE_JSON" 2>/dev/null; then OC_EDITABLE=no; OC_MOTIVO="opencode.json no es JSON valido"
    else
      tipo="$(jq -r '.instructions | type' "$OPENCODE_JSON")"
      [[ $tipo == null || $tipo == array ]] || { OC_EDITABLE=no; OC_MOTIVO="\"instructions\" es $tipo y deberia ser una lista"; }
    fi
  fi
fi

# old names (v1 and Spanish test versions) -> English names
# nombres antiguos (v1 y versiones de prueba en castellano) -> nombres en inglés
MIGRAR=()
declare -A NUEVO_NOMBRE=( [INDICE.md]=INDEX.md [MIS-NORMAS.md]=MY-RULES.md [GUIA.md]=GUIDE.md [temas]=topics )
if [[ -d $CORTEX ]]; then
  for viejo in INDICE.md MIS-NORMAS.md GUIA.md temas; do
    [[ -e $CORTEX/$viejo ]] || continue
    if [[ -e $CORTEX/${NUEVO_NOMBRE[$viejo]} ]]; then
      c_err "$(t "Existen a la vez $viejo y ${NUEVO_NOMBRE[$viejo]} en $CORTEX: revisalo a mano antes de instalar." "Both $viejo and ${NUEVO_NOMBRE[$viejo]} exist in $CORTEX: check by hand before installing.")"
      exit 1
    fi
    MIGRAR+=("$viejo")
  done
  [[ -e $CORTEX/INSTRUCCIONES.md ]] && MIGRAR+=(INSTRUCCIONES.md)
fi
# backups that a previous version already pushed to git
# backups que una versión anterior ya subió a git
BK_YA_EN_GIT=0
SYNC_PREVIO="$( { sed -n 's/^SYNC_BACKUPS=//p' "$CONF_FILE" 2>/dev/null || true; } | tail -1)"
if [[ $SYNC_PREVIO != si && -d $CORTEX/.git ]] && command -v git >/dev/null; then
  BK_YA_EN_GIT=$(git -C "$CORTEX" ls-files backup-configs 2>/dev/null | wc -l)
fi

# installed version and state of INSTRUCTIONS.md
# versión instalada y estado de INSTRUCTIONS.md
VER_INST=""
[[ -f $CONF_FILE ]] && VER_INST="$(sed -n 's/^VERSION=//p' "$CONF_FILE" | tail -1)"
INSTR_ESTADO=nuevo            # nuevo (new) | gestionado (managed) | antiguo (old)
if [[ -f $CORTEX/INSTRUCTIONS.md ]]; then
  if grep -q '^<!-- ia-cortex:instructions v' "$CORTEX/INSTRUCTIONS.md"; then
    INSTR_ESTADO=gestionado
    [[ -z $VER_INST ]] && VER_INST="$(sed -n 's/^<!-- ia-cortex:instructions v\([^ ]*\) .*/\1/p' "$CORTEX/INSTRUCTIONS.md" | head -1)"
  else
    INSTR_ESTADO=antiguo
  fi
fi
[[ -z $VER_INST && -f $CONF_FILE ]] && VER_INST="1.x (sin version)"

# --- 3. plan ----------------------------------------------------------------------
echo
c_info "$(t "PLAN" "PLAN")"
YA=""; [[ -d $CORTEX ]] && YA="$(t "(ya existe: no se pisan notas)" "(already exists: notes are not overwritten)")"
echo "$(t "  Ruta del cortex : $CORTEX $YA" "  Cortex path     : $CORTEX $YA")"
[[ -n $RUTA_ANTERIOR && $RUTA_ANTERIOR != "$CORTEX" ]] && \
  c_warn "$(t "  Ruta anterior   : $RUTA_ANTERIOR (se actualizan las referencias; la carpeta vieja NO se mueve ni se borra)" "  Previous path   : $RUTA_ANTERIOR (references are updated; the old folder is NOT moved or deleted)")"
if [[ -z $VER_INST ]]; then
  echo "$(t "  Version         : $VERSION (instalacion nueva)" "  Version         : $VERSION (new install)")"
elif [[ $VER_INST == "$VERSION" ]]; then
  echo "$(t "  Version         : $VERSION (la misma que ya tienes: reinstalacion)" "  Version         : $VERSION (same as installed: reinstall)")"
elif [[ $VER_INST == 1.x* ]] || [[ "$(printf '%s\n' "$VER_INST" "$VERSION" | sort -V | tail -1)" == "$VERSION" ]]; then
  c_ok "$(t "  Version         : $VER_INST -> $VERSION (actualizacion)" "  Version         : $VER_INST -> $VERSION (update)")"
else
  c_warn "$(t "  Version         : $VER_INST -> $VERSION  ATENCION: estas instalando una version MAS ANTIGUA" "  Version         : $VER_INST -> $VERSION  WARNING: you are installing an OLDER version")"
fi
if (( ${#MIGRAR[@]} )); then
  c_warn "$(t "  Migracion       : el cortex usa nombres antiguos en castellano; se renombran a" "  Migration       : the cortex uses old Spanish names; they are renamed to")"
  c_warn "$(t "                    ingles (con git mv si usa git, para conservar el historial):" "                    English (with git mv if it uses git, to keep history):")"
  for v in "${MIGRAR[@]}"; do
    if [[ $v == INSTRUCCIONES.md ]]; then c_warn "$(t "                      INSTRUCCIONES.md -> sustituido por INSTRUCTIONS.md + GUIDE.md (copia previa)" "                      INSTRUCCIONES.md -> replaced by INSTRUCTIONS.md + GUIDE.md (backup first)")"
    else c_warn "$(t "                      $v -> ${NUEVO_NOMBRE[$v]}" "                      $v -> ${NUEVO_NOMBRE[$v]}")"; fi
  done
  c_warn "$(t "                    Tambien los INDICE.md de cada area, los enlaces y las cabeceras de las notas." "                    Also each area's INDICE.md, the links and the note headers.")"
fi
if (( BK_YA_EN_GIT > 0 )); then
  c_warn "$(t "  Backups en git  : $BK_YA_EN_GIT fichero(s) de backup-configs/ ya estan en git (version anterior)." "  Backups in git  : $BK_YA_EN_GIT file(s) of backup-configs/ are already in git (older version).")"
  c_warn "$(t "                    Si eliges no subir backups, dejan de subirse, pero lo ya subido sigue" "                    If you choose not to push backups they stop being pushed, but what was")"
  c_warn "$(t "                    en el historial del repo. Para borrarlo tambien de ahi hay que reescribir" "                    already pushed stays in the repo history. Removing it from there needs")"
  c_warn "$(t "                    el historial (git filter-repo) o empezar un repo nuevo." "                    a history rewrite (git filter-repo) or a fresh repo.")"
fi
echo "  Claude Code     : $(siono "$HAY_CLAUDE")"
echo "  OpenCode        : $(siono "$HAY_OPENCODE")"
echo
echo "$(t "  1. Crear (si faltan) INDEX.md, MY-RULES.md, topics/, projects/, agents/, backup-configs/" "  1. Create (if missing) INDEX.md, MY-RULES.md, topics/, projects/, agents/, backup-configs/")"
[[ -d $CORTEX && ( ! -d $CORTEX/projects || ! -d $CORTEX/agents ) ]] && \
echo "$(t "     (projects/ y agents/ se crean vacias; tus notas de topics/ no se tocan)" "     (projects/ and agents/ are created empty; your topics/ notes are not touched)")"
echo "$(t "     y crear o actualizar GUIDE.md (reglas para escribir; solo se lee al escribir) y README.md" "     and create or update GUIDE.md (writing rules; read only when writing) and README.md")"
case $INSTR_ESTADO in
  nuevo)      echo "$(t "     y crear INSTRUCTIONS.md (normas base de ia-cortex)" "     and create INSTRUCTIONS.md (ia-cortex base rules)")" ;;
  gestionado) echo "$(t "     y actualizar INSTRUCTIONS.md a la version $VERSION (copia previa si cambia)" "     and update INSTRUCTIONS.md to version $VERSION (backup first if it changes)")" ;;
  antiguo)    c_warn "$(t "     INSTRUCTIONS.md es de una version antigua sin control de versiones:" "     INSTRUCTIONS.md is from an old version without version control:")"
              c_warn "$(t "     se preguntara si sustituirlo (copia previa). Tus normas propias van en MY-RULES.md" "     you will be asked whether to replace it (backup first). Your own rules go in MY-RULES.md")" ;;
esac
echo "$(t "  2. Copiar configuracion actual a backup-configs/<ia>/<fecha>/ (nunca credenciales ni conversaciones;" "  2. Back up current config to backup-configs/<ia>/<date>/ (never credentials or conversations;")"
echo "$(t "     sin duplicar copias iguales; limite de tamano BACKUP_MAX_MB)" "     no duplicate copies; size limit BACKUP_MAX_MB)")"
[[ $HAY_CLAUDE == si ]] && \
echo "$(t "  3. Claude: anadir/actualizar en $CLAUDE_MD un bloque entre marcadores que importa el cortex" "  3. Claude: add/update in $CLAUDE_MD a block between markers that imports the cortex")"
if [[ $HAY_OPENCODE == si ]]; then
  if [[ $OC_EDITABLE == no ]]; then
    c_warn "$(t "  4. OpenCode: no se edita ($OC_MOTIVO); te dire que lineas anadir a mano" "  4. OpenCode: not edited ($OC_MOTIVO); you will get the lines to add by hand")"
  else
    echo "$(t "  4. OpenCode: anadir el cortex a \"instructions\" en $OPENCODE_JSON" "  4. OpenCode: add the cortex to \"instructions\" in $OPENCODE_JSON")"
  fi
fi
echo "$(t "  5. Copiar los scripts y el comando ia-cortex.md a $CORTEX/scripts/" "  5. Copy the scripts and the ia-cortex.md command to $CORTEX/scripts/")"
echo "$(t "     e instalar el comando /ia-cortex en Claude y OpenCode" "     and install the /ia-cortex command in Claude and OpenCode")"
echo "$(t "  6. Preguntar si quieres git (con hook que revisa secretos en cada push)," "  6. Ask whether you want git (with a hook that checks secrets on every push),")"
echo "$(t "     si subir backup-configs/ y, opcionalmente, crear el repo privado en GitHub" "     whether to push backup-configs/ and, optionally, create the private GitHub repo")"
echo
if [[ $DRY_RUN == si ]]; then
  c_info "$(t "--dry-run: este es el plan. No se ha cambiado nada." "--dry-run: this is the plan. Nothing was changed.")"; exit 0
fi
preguntar_sn "$(t "Seguir?" "Continue?")" N || { c_warn "$(t "Cancelado. No se ha cambiado nada." "Cancelled. Nothing was changed.")"; exit 0; }

# --- backups / copias de seguridad (install + uninstall) --------------------------
# BK = backups folder. Each run uses its own unique date folder (FECHA_BK).
# If a file is the same as its last copy, that copy is MOVED to the new date
# (never two identical copies in a row); if it has changed, it is copied.
# If BK goes over BACKUP_MAX_MB, the oldest copies are deleted, but never the
# last copy of each file. The biggest go first (same size: the oldest first).
# BK = carpeta de backups. Cada ejecución usa una carpeta de fecha única (FECHA_BK).
# Si un fichero está igual que su última copia, esa copia se MUEVE a la fecha
# nueva (no hay dos copias seguidas iguales); si ha cambiado, se copia.
# Si BK supera BACKUP_MAX_MB, se borran las copias más antiguas, pero nunca la
# última copia de cada fichero. Se borra primero lo que más ocupa (a igual
# tamaño, lo más antiguo).
preparar_backups() {   # preparar_backups <folder/carpeta>
  BK="$1"; FECHA_BK="$FECHA"; local n=2
  while compgen -G "$BK/*/$FECHA_BK" >/dev/null; do FECHA_BK="${FECHA}_$n"; n=$((n+1)); done
}
fechas_de() {   # fechas_de <ai/ia>  -> date folders, newest first / carpetas de fecha, de la más nueva a la más antigua
  [[ -d $BK/$1 ]] && find "$BK/$1" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sort -r
}
ultima_copia() {   # ultima_copia <ai/ia> <name/nombre> -> path of the latest copy / ruta de la copia más reciente
  local f
  while IFS= read -r f; do
    [[ -e $BK/$1/$f/$2 ]] && { echo "$BK/$1/$f/$2"; return 0; }
  done < <(fechas_de "$1")
  return 0
}
iguales() {
  if [[ -f $1 && -f $2 ]]; then cmp -s "$1" "$2"
  elif [[ -d $1 && -d $2 ]]; then diff -rq "$1" "$2" >/dev/null 2>&1
  else return 1; fi
}
# Never copied: Claude account skills cache (it regenerates itself)
# Lo que nunca se copia: caché de skills de la cuenta de Claude (se regenera sola)
EXCLUIR_BACKUP=("claude:skills/synced")
backup_item() {   # backup_item <ai/ia> <source/origen> [subfolder/subcarpeta]  -> copy in / copia en $BK/<ia>/$FECHA_BK/
  local ia="$1" src="$2" sub="${3:-}" nombre destdir prev ex tmpb=""
  [[ -e $src ]] || return 0
  # if something inside this folder is excluded, it is copied first without it
  # si hay algo excluido dentro de esta carpeta, se copia primero sin ello
  for ex in "${EXCLUIR_BACKUP[@]}"; do
    if [[ ${ex%%:*} == "$ia" && ${ex#*:} == "$(basename "$src")/"* && -e $src/${ex#*:*/} ]]; then
      [[ -z $tmpb ]] && { tmpb="$(mktemp -d)"; cp -a "$src" "$tmpb/"; src="$tmpb/$(basename "$src")"; }
      rm -rf -- "${src:?}/${ex#*:*/}"
    fi
  done
  nombre="$(basename "$src")"; [[ -n $sub ]] && nombre="$sub/$nombre"
  destdir="$BK/$ia/$FECHA_BK"; [[ -n $sub ]] && destdir="$destdir/$sub"
  prev="$(ultima_copia "$ia" "$nombre")"
  mkdir -p "$destdir"
  if [[ -n $prev ]] && iguales "$src" "$prev"; then
    if [[ $prev != "$BK/$ia/$FECHA_BK/$nombre" ]]; then
      mv "$prev" "$destdir/"
      find "$BK/$ia" -mindepth 1 -type d -empty -delete 2>/dev/null || true
    fi
    echo "$(t "    $nombre (sin cambios: la copia anterior pasa a esta fecha)" "    $nombre (unchanged: the previous copy moves to this date)")"
  else
    cp -a "$src" "$destdir/"
    echo "    $nombre"
  fi
  [[ -n $tmpb ]] && rm -rf -- "$tmpb"
  return 0
}
podar_backups() {   # deletes old copies if BK goes over BACKUP_MAX_MB / borra copias antiguas si BK supera BACKUP_MAX_MB
  local max_kb=$(( ${BACKUP_MAX_MB:-50} * 1024 )) fecha ia item f2 hay_nueva borradas=0
  [[ -d $BK ]] || return 0
  (( $(du -sk "$BK" | cut -f1) <= max_kb )) && return 0
  while IFS=$'\t' read -r fecha ia item; do
    (( $(du -sk "$BK" | cut -f1) <= max_kb )) && break
    [[ -n $fecha && -n $ia && -n $item && -e $BK/$ia/$fecha/$item ]] || continue
    hay_nueva=no
    while IFS= read -r f2; do
      [[ $f2 > $fecha && -e $BK/$ia/$f2/$item ]] && { hay_nueva=si; break; }
    done < <(fechas_de "$ia")
    [[ $hay_nueva == si ]] || continue          # last copy: not deleted / es la última copia: no se borra
    rm -rf -- "${BK:?}/$ia/$fecha/$item"; borradas=$((borradas+1))
    find "$BK/$ia" -mindepth 1 -type d -empty -delete 2>/dev/null || true
  done < <(for d in "$BK"/*/; do
             ia="$(basename "$d")"
             while IFS= read -r fecha; do
               for e in "$BK/$ia/$fecha"/* "$BK/$ia/$fecha"/.[!.]*; do
                 [[ -e $e ]] && printf '%s\t%s\t%s\t%s\n' "$(du -sk "$e" | cut -f1)" "$fecha" "$ia" "$(basename "$e")"
               done
             done < <(fechas_de "$ia")
           done | sort -t $'\t' -k1,1nr -k2,2 | cut -f2-)
  (( borradas )) && c_info "$(t "Backups: borradas $borradas copia(s) antigua(s) (limite ${BACKUP_MAX_MB:-50} MB)" "Backups: deleted $borradas old copy(ies) (limit ${BACKUP_MAX_MB:-50} MB)")"
  (( $(du -sk "$BK" | cut -f1) > max_kb )) && \
    c_warn "$(t "Backups: siguen ocupando mas de ${BACKUP_MAX_MB:-50} MB (solo quedan ultimas copias). Sube BACKUP_MAX_MB en $CONF_FILE" "Backups: still over ${BACKUP_MAX_MB:-50} MB (only latest copies left). Raise BACKUP_MAX_MB in $CONF_FILE")"
  return 0
}

BACKUP_MAX_MB="$( { sed -n 's/^BACKUP_MAX_MB=//p' "$CONF_FILE" 2>/dev/null || true; } | tail -1)"
[[ $BACKUP_MAX_MB =~ ^[0-9]+$ ]] || BACKUP_MAX_MB=50
mkdir -p "$CORTEX/backup-configs"
preparar_backups "$CORTEX/backup-configs"

# --- migration of old names / migración de nombres antiguos -----------------------
if (( ${#MIGRAR[@]} )); then
  echo
  c_info "$(t "Migrando nombres antiguos a ingles..." "Migrating old names to English...")"
  ES_GIT=no; [[ -d $CORTEX/.git ]] && command -v git >/dev/null && ES_GIT=si
  mover() {   # mover <source/origen> <dest/destino> (git mv if in git / si está en git)
    if [[ $ES_GIT == si ]] && git -C "$CORTEX" ls-files --error-unmatch -- "$1" >/dev/null 2>&1; then
      git -C "$CORTEX" mv -- "$1" "$2"
    else
      mv -- "$CORTEX/$1" "$CORTEX/$2"
    fi
  }
  for v in "${MIGRAR[@]}"; do
    if [[ $v == INSTRUCCIONES.md ]]; then
      backup_item ia-cortex "$CORTEX/INSTRUCCIONES.md" >/dev/null
      if [[ $ES_GIT == si ]] && git -C "$CORTEX" ls-files --error-unmatch INSTRUCCIONES.md >/dev/null 2>&1; then
        git -C "$CORTEX" rm -q INSTRUCCIONES.md
      else rm -f -- "$CORTEX/INSTRUCCIONES.md"; fi
      echo "$(t "    INSTRUCCIONES.md -> retirado (copia en backup-configs/ia-cortex/$FECHA_BK/)" "    INSTRUCCIONES.md -> retired (backup in backup-configs/ia-cortex/$FECHA_BK/)")"
    else
      mover "$v" "${NUEVO_NOMBRE[$v]}"; echo "$(t "    $v -> ${NUEVO_NOMBRE[$v]}" "    $v -> ${NUEVO_NOMBRE[$v]}")"
    fi
  done
  # indexes of each area
  # índices de cada área
  if [[ -d $CORTEX/topics ]]; then
    while IFS= read -r f; do
      d="$(dirname "${f#"$CORTEX"/}")"
      [[ -e $CORTEX/$d/INDEX.md ]] || { mover "$d/INDICE.md" "$d/INDEX.md"; echo "$(t "    $d/INDICE.md -> $d/INDEX.md" "    $d/INDICE.md -> $d/INDEX.md")"; }
    done < <(find "$CORTEX/topics" -type f -name INDICE.md | sort)
  fi
  # index links and note headers
  # enlaces de los índices y cabeceras de las notas
  TMP="$(mktemp)"
  while IFS= read -r f; do
    sed -e 's#](temas/#](topics/#g' -e 's#INDICE\.md)#INDEX.md)#g' "$f" > "$TMP"
    cmp -s "$TMP" "$f" || { cat "$TMP" > "$f"; echo "    $(t "enlaces actualizados" "links updated"): ${f#"$CORTEX"/}"; }
  done < <( { [[ -f $CORTEX/INDEX.md ]] && echo "$CORTEX/INDEX.md"; [[ -d $CORTEX/topics ]] && find "$CORTEX/topics" -type f -name INDEX.md; } | sort )
  if [[ -d $CORTEX/topics ]]; then
    while IFS= read -r f; do
      awk 'NR==1 && $0=="---" {cab=1; print; next}
           cab && $0=="---" {cab=0; print; next}
           cab { sub(/^actualizado:/, "updated:"); sub(/^estado:/, "status:");
                 sub(/verificado/, "verified"); sub(/pendiente/, "pending"); sub(/obsoleto/, "obsolete") }
           {print}' "$f" > "$TMP"
      cmp -s "$TMP" "$f" || { cat "$TMP" > "$f"; echo "    $(t "cabecera traducida" "header translated"): ${f#"$CORTEX"/}"; }
    done < <(find "$CORTEX/topics" -type f -name '*.md' ! -name INDEX.md | sort)
  fi
  rm -f "$TMP"
  c_ok "$(t "Migracion hecha" "Migration done")"
fi

# --- 4. structure / estructura ----------------------------------------------------
# topics/ (general knowledge), projects/ (one project only), agents/ (catalog).
# Coming from 2.x, projects/ and agents/ are simply created empty.
# topics/ (conocimiento general), projects/ (solo un proyecto), agents/ (catálogo).
# Desde la 2.x, projects/ y agents/ simplemente se crean vacías.
for p in topics projects agents; do
  [[ -d $CORTEX/$p ]] || { mkdir -p "$CORTEX/$p"; [[ $p == topics ]] || c_ok "$(t "Creada la carpeta $p/" "Created folder $p/")"; }
  touch "$CORTEX/$p/.gitkeep"
done
mkdir -p "$CORTEX/backup-configs" "$CORTEX/scripts"

# copy of the scripts (from the folder this installer is in)
# copia de los scripts (desde la carpeta donde está este instalador)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ $SCRIPT_DIR != "$CORTEX/scripts" ]]; then
  for s in install.sh uninstall.sh check.sh sync.sh update.sh agents.sh scan.sh manual.sh ia-cortex.md; do
    if [[ -f $SCRIPT_DIR/$s ]]; then
      cp -f "$SCRIPT_DIR/$s" "$CORTEX/scripts/$s"
      [[ $s == *.sh ]] && chmod +x "$CORTEX/scripts/$s"
      c_ok "$(t "Copiado scripts/$s" "Copied scripts/$s")"
    else
      c_warn "$(t "No encuentro $s junto al instalador (no se copia)" "$s not found next to the installer (not copied)")"
    fi
  done
  # folders owned by ia-cortex: replaced as a whole with each version
  # carpetas de ia-cortex: se sustituyen enteras con cada versión
  for d in flows agent-templates docs; do
    if [[ -d $SCRIPT_DIR/$d ]]; then
      rm -rf -- "${CORTEX:?}/scripts/$d"
      cp -r "$SCRIPT_DIR/$d" "$CORTEX/scripts/$d"
      c_ok "$(t "Copiado scripts/$d/" "Copied scripts/$d/")"
    else
      c_warn "$(t "No encuentro $d/ junto al instalador (no se copia)" "$d/ not found next to the installer (not copied)")"
    fi
  done
fi

# language of the content the AI writes (notes, indexes, MY-RULES.md)
# idioma del contenido que escribe la IA (notas, índices, MY-RULES.md)
CONTENT_LANG="$( { sed -n 's/^CONTENT_LANG=//p' "$CONF_FILE" 2>/dev/null || true; } | tail -1)"
CONTENT_LANG="${CONTENT_LANG:-en}"
case "$CONTENT_LANG" in
  en) LANG_NOMBRE="English" ;;  es) LANG_NOMBRE="Spanish" ;;
  *)  LANG_NOMBRE="$CONTENT_LANG" ;;
esac

generar_instrucciones() {   # LOADED IN EVERY SESSION: keep it short / SE CARGA EN CADA SESIÓN: que sea corto
cat <<EOF
<!-- ia-cortex:instructions v$VERSION (do not edit: updated with each version; your rules go in MY-RULES.md) -->
# ia-cortex: shared memory

Cortex path: $CORTEX
Content language: $LANG_NOMBRE

- The cortex is the source of truth. Three parts: topics/ (general knowledge),
  projects/<name>/ (only for one project) and agents/ (agent catalog).
  Look things up: INDEX.md (already loaded) -> the next INDEX.md -> the note.
  Open only what the task needs; if unclear, search by keyword. Check it
  before asking me something that may already be written down.
- Your own memory: only for this session or project; if something is useful in
  general, offer to move it to the cortex. If a fact does not come from the
  cortex, say where it comes from.
- Do not use data from notes with "status: obsolete".
- MY-RULES.md holds my own rules about the cortex: they override these.
- BEFORE writing, editing, deleting or reorganizing anything in the cortex, or
  changing any config file, read GUIDE.md and follow it.
- Write everything you store in the cortex (notes, index lines, MY-RULES.md) in
  the content language above, even if I talk to you in another language.
  Always reply to me in my own language.
- When a task taught us something lasting, offer to store it. Classify each
  fact: useful outside this project? yes -> topics/, no -> projects/<name>/.
- If I ask to view or manage topics, projects, agents or rules (with or
  without /ia-cortex), read scripts/ia-cortex.md and follow it.
- Never store passwords, tokens or keys. Nothing is written without showing me
  the change and getting my OK. Push only with my OK.
EOF
}

generar_guia() {   # READ ONLY WHEN WRITING: details go here / SOLO SE LEE AL ESCRIBIR: aquí van los detalles
cat <<EOF
<!-- ia-cortex:guide v$VERSION (do not edit: updated with each version; your rules go in MY-RULES.md) -->
# ia-cortex: guide for writing to the cortex

## Organization (layered indexes)
- INDEX.md (root) has one line per AREA (or per standalone note). Each area is
  a folder topics/<area>/ with its own INDEX.md, one line per note or sub-area.
  Links in each index are relative to its folder. Example:
    INDEX.md                  - [Homelab](topics/homelab/INDEX.md): NAS, router, backups
    topics/homelab/INDEX.md   - [NAS](nas.md): NAS model, IP, shares, backup schedule
- Each line says what it contains (never "misc"). No index over 40 entries.
- A standalone note in topics/ while it is a single thing. When a subject has
  or will have several notes, create its folder with its INDEX.md and link it
  from the index above. At most 2 folder levels (topics/area/sub-area/).
- Names: lowercase with hyphens, no spaces; zero-padded numbers (class-01,
  class-02...) so they sort well. Content in the content language
  (INSTRUCTIONS.md).
- If an index goes over 30 entries, propose grouping into areas or sub-areas.
  Move with git mv (keeps history) and update every affected index.

## Storing and editing notes
- Propose the file and the exact text; wait for my OK before writing.
- Update the existing note instead of creating another or duplicating info.
- If a fact changes (an IP, a retired service...), fix the old line instead of
  adding exceptions or "now it is..." below: the old value stays in git.
- Short, concrete notes. Never paste conversations or long outputs.
- NEVER store passwords, tokens, keys or the content of credential files.
- Every note starts with this header (update it when editing; if a note lacks
  it, add it and show me):
    ---
    updated: YYYY-MM-DD
    status: verified | pending | obsolete
    ---
  verified = facts I gave you or that were checked; pending = some things are
  unconfirmed; obsolete = no longer valid: do not use it and offer to delete it.

## Topic or project
- Classify each fact, not the whole session. Ask: "would it help outside this
  project?" Yes -> topics/. No -> projects/<name>/ (patches, decisions,
  problems solved there). Propose everything together, one line per fact with
  its destination; I confirm or move. If in doubt, ask.
- Each fact lives in one place: link, do not copy. The project's INDEX.md has
    Related topics: topics/erp/INDEX.md, topics/homelab/nas.md
  and each of those topics has
    Related projects: projects/erp-clock-in/
  (paths relative to the cortex, comma separated; read them only if needed).
  Keep both sides in step when adding or removing one.
- Move a fact from a project to topics/ only if it is clearly general, and
  with my OK.

## Projects
- projects/INDEX.md: one line per active project (link it from INDEX.md with
  the first project). Each project is a folder projects/<name>/ whose INDEX.md
  starts with
    ---
    updated: YYYY-MM-DD
    status: active | archived
    ---
  then: what it is (1-2 lines), path of its code, type, production (what not
  to touch, how it is deployed), stack and how to test, its own rules, team
  (agents, model and effort), Related topics, and one line per note.
- Project notes follow the same rules as topics (header, names, indexes),
  with at most 2 folder levels inside the project.
- Archived: status archived and its line moves from projects/INDEX.md to
  projects/ARCHIVED.md (not loaded: open it only if I ask). Unarchive is the
  reverse. Never delete a project without my explicit OK.
- New project: scripts/flows/init-project.md.

## Agents
- agents/INDEX.md: one line per agent (link it from INDEX.md with the first
  one). One file per agent, made from a base template in
  scripts/agent-templates/ (never edit those: updated with each version).
  Details: scripts/flows/agents.md.

## Config backups
- Before changing any config file, copy it to
  backup-configs/<program>/<YYYY-MM-DD_HHMMSS>/ keeping its original path
  (e.g. backup-configs/system/2026-12-07_093000/etc/fstab).
- If the file belongs to root, tell me: copying it will need sudo.
- Never copy credential files (e.g. ~/.ssh/, .env files, *credentials* files,
  ~/.claude/.credentials.json, ~/.claude.json).

## Git
- If the cortex is a git repo, after changing it propose a commit with a short
  message. Never push without my OK. To sync machines: scripts/sync.sh
  (or /ia-cortex sync).
EOF
}

# instalar_gestionado <file> <function> <marker> [first line of old versions
#   without a marker, also treated as ia-cortex's]: creates or updates a file
#   that ia-cortex controls (backing it up first if it changes)
# instalar_gestionado <fichero> <función> <marcador> [primera línea de versiones
#   antiguas sin marcador, que también se consideran de ia-cortex]: crea o
#   actualiza un fichero que ia-cortex controla (con copia previa si cambia)
instalar_gestionado() {
  local f="$1" gen="$2" marca="$3" antiguo="${4:-}" nombre tmp
  nombre="$(basename "$f")"; tmp="$(mktemp)"; "$gen" > "$tmp"
  if [[ ! -f $f ]]; then
    cat "$tmp" > "$f"; c_ok "$(t "Creado $nombre (v$VERSION)" "Created $nombre (v$VERSION)")"
  elif [[ -n $antiguo ]] && ! grep -q "^<!-- ia-cortex:$marca v" "$f" && [[ "$(head -n1 "$f")" == "$antiguo" ]]; then
    backup_item ia-cortex "$f" >/dev/null
    cat "$tmp" > "$f"
    c_ok "$(t "$nombre de una version anterior sustituido por el de v$VERSION (copia en backup-configs/ia-cortex/$FECHA_BK/)" "$nombre from an older version replaced with the v$VERSION one (backup in backup-configs/ia-cortex/$FECHA_BK/)")"
  elif ! grep -q "^<!-- ia-cortex:$marca v" "$f"; then
    c_warn "$(t "$nombre existe pero no es de ia-cortex: no se toca" "$nombre exists but is not from ia-cortex: left untouched")"
  elif cmp -s "$tmp" "$f"; then
    c_info "$(t "$nombre ya esta al dia (v$VERSION)" "$nombre already up to date (v$VERSION)")"
  else
    backup_item ia-cortex "$f" >/dev/null
    cat "$tmp" > "$f"
    c_ok "$(t "$nombre actualizado a v$VERSION (anterior en backup-configs/ia-cortex/$FECHA_BK/)" "$nombre updated to v$VERSION (previous one in backup-configs/ia-cortex/$FECHA_BK/)")"
  fi
  rm -f "$tmp"
}

INSTR="$CORTEX/INSTRUCTIONS.md"
if [[ $INSTR_ESTADO == antiguo ]]; then
  echo
  c_warn "$(t "INSTRUCTIONS.md es de una version antigua (sin control de versiones)." "INSTRUCTIONS.md is from an old version (without version control).")"
  echo "$(t "  Si le anadiste normas propias, pasalas despues a MY-RULES.md (habra copia)." "  If you added your own rules to it, move them to MY-RULES.md afterwards (a backup is kept).")"
  if preguntar_sn "$(t "Sustituirlo por el de la version $VERSION?" "Replace it with the version $VERSION one?")" N; then
    backup_item ia-cortex "$INSTR" >/dev/null
    generar_instrucciones > "$INSTR"
    c_ok "$(t "INSTRUCTIONS.md sustituido por el de v$VERSION (anterior en backup-configs/ia-cortex/$FECHA_BK/)" "INSTRUCTIONS.md replaced with the v$VERSION one (previous one in backup-configs/ia-cortex/$FECHA_BK/)")"
  else
    c_warn "$(t "INSTRUCTIONS.md antiguo conservado: no tendra las mejoras de la v$VERSION" "Old INSTRUCTIONS.md kept: it will not have the v$VERSION improvements")"
  fi
else
  instalar_gestionado "$INSTR" generar_instrucciones instructions
fi
instalar_gestionado "$CORTEX/GUIDE.md" generar_guia guide

if [[ ! -f $CORTEX/MY-RULES.md ]]; then
cat > "$CORTEX/MY-RULES.md" <<'EOF'
# My rules about the cortex
<!-- Your own rules on how to use the cortex. ia-cortex never changes this file.
     If they clash with INSTRUCTIONS.md or GUIDE.md, these win. Example:
- Work notes go in topics/work/
-->
EOF
  c_ok "$(t "Creado MY-RULES.md" "Created MY-RULES.md")"
fi

if [[ ! -f $CORTEX/INDEX.md ]]; then
cat > "$CORTEX/INDEX.md" <<'EOF'
# ia-cortex index
<!-- One line per area (or standalone note), saying what it contains:
- [Homelab](topics/homelab/INDEX.md): NAS, router, backups
- [Media server](topics/media-server.md): home media server
Each area has its own INDEX.md with one line per note. -->
EOF
  c_ok "$(t "Creado INDEX.md" "Created INDEX.md")"
fi

generar_readme() {
cat <<EOF
<!-- ia-cortex:readme v$VERSION (do not edit: updated with each version) -->
# ia-cortex

Shared Markdown memory for Claude Code and OpenCode (version $VERSION).

- INSTRUCTIONS.md: base rules (loaded every session; updated with each version).
- GUIDE.md: detailed rules for writing (read only when writing; updated with each version).
- MY-RULES.md: your own rules about the cortex (never touched by ia-cortex).
- INDEX.md: root index, one line per area (loaded every session).
- topics/: general knowledge, grouped in areas, each with its own INDEX.md.
- projects/: what only matters in one project, one folder per project.
- agents/: your agent catalog (one file per agent).
- backup-configs/: dated config backups.
- scripts/: install.sh, uninstall.sh, check.sh, sync.sh, update.sh, agents.sh, scan.sh, manual.sh,
  the /ia-cortex command, its flows, the agent templates and the manual.

Full documentation: README of the ia-cortex repository.
EOF
}
instalar_gestionado "$CORTEX/README.md" generar_readme readme "# ia-cortex"

if [[ ! -f $CORTEX/.gitignore ]]; then
cat > "$CORTEX/.gitignore" <<'EOF'
# Just in case: never push credentials
# Por si acaso: nunca subir credenciales
.credentials.json
.claude.json
auth.json
*.key
*.pem
.env
EOF
fi

# --- 5. backups / copias de seguridad ---------------------------------------------
if [[ $HAY_CLAUDE == si ]]; then
  c_info "$(t "Copia de Claude en backup-configs/claude/$FECHA_BK" "Backing up Claude in backup-configs/claude/$FECHA_BK")"
  for f in CLAUDE.md settings.json skills agents commands rules output-styles; do
    backup_item claude "$CLAUDE_DIR/$f"
  done
fi
if [[ $HAY_OPENCODE == si ]]; then
  c_info "$(t "Copia de OpenCode en backup-configs/opencode/$FECHA_BK" "Backing up OpenCode in backup-configs/opencode/$FECHA_BK")"
  for f in opencode.json opencode.jsonc AGENTS.md agent agents command commands; do
    backup_item opencode "$OPENCODE_DIR/$f"
  done
fi
podar_backups

# --- 6. Claude: block with @imports / bloque con @imports -------------------------
if [[ $HAY_CLAUDE == si ]]; then
  mkdir -p "$CLAUDE_DIR"
  touch "$CLAUDE_MD"
  # block title in the content language (Spanish only if CONTENT_LANG=es)
  # título del bloque en el idioma del contenido (castellano solo si CONTENT_LANG=es)
  TITULO_BLOQUE="## Shared memory (ia-cortex)"
  [[ $CONTENT_LANG == es ]] && TITULO_BLOQUE="## Memoria compartida (ia-cortex)"
  BLOQUE="$MARCA_INI
$TITULO_BLOQUE
@$CORTEX_CLAUDE/INSTRUCTIONS.md
@$CORTEX_CLAUDE/MY-RULES.md
@$CORTEX_CLAUDE/INDEX.md
$MARCA_FIN"
  if (( BLOQUE_EXISTE == 1 )); then
    # replace the existing block
    # sustituir el bloque existente
    TMP="$(mktemp)"
    INI="$MARCA_INI" FIN="$MARCA_FIN" BLOQUE="$BLOQUE" awk '
      $0==ENVIRON["INI"] {print ENVIRON["BLOQUE"]; salto=1; next}
      $0==ENVIRON["FIN"] {salto=0; next}
      !salto {print}' "$CLAUDE_MD" > "$TMP"
    cat "$TMP" > "$CLAUDE_MD"; rm -f "$TMP"
    c_ok "$(t "Claude: bloque ia-cortex actualizado en CLAUDE.md" "Claude: ia-cortex block updated in CLAUDE.md")"
  else
    printf '\n%s\n' "$BLOQUE" >> "$CLAUDE_MD"
    c_ok "$(t "Claude: bloque ia-cortex anadido al final de CLAUDE.md" "Claude: ia-cortex block added at the end of CLAUDE.md")"
  fi

  # old .bak rule (backups now go to the cortex)
  # only .bak lines that do NOT mention ia-cortex; exactly those are deleted
  # norma antigua de .bak (ahora las copias van al cortex)
  # solo las líneas con .bak que NO mencionan ia-cortex; se borran exactamente esas
  LINEAS_BAK="$(grep -n '\.bak' "$CLAUDE_MD" | grep -v 'ia-cortex' || true)"
  if [[ -n $LINEAS_BAK ]]; then
    echo
    c_warn "$(t "En CLAUDE.md hay una norma con .bak (ahora las copias van al cortex):" "CLAUDE.md has a rule about .bak (backups now go to the cortex):")"
    echo "$LINEAS_BAK"
    if preguntar_sn "$(t "Borrar esa(s) linea(s)? (la copia ya esta en backup-configs)" "Delete that line(s)? (the backup is already in backup-configs)")" N; then
      NUMS="$(echo "$LINEAS_BAK" | cut -d: -f1 | tr '\n' ' ')"
      TMP="$(mktemp)"
      NUMS="$NUMS" awk 'BEGIN {n=split(ENVIRON["NUMS"], a, " "); for (i=1; i<=n; i++) borrar[a[i]]=1}
                        !(NR in borrar)' "$CLAUDE_MD" > "$TMP"
      cat "$TMP" > "$CLAUDE_MD"; rm -f "$TMP"
      c_ok "$(t "Linea(s) con .bak eliminada(s): $NUMS" "Line(s) with .bak deleted: $NUMS")"
    fi
  fi
fi

# --- 6b. /ia-cortex command / comando /ia-cortex ----------------------------------
# (the previous config is already backed up in backup-configs, commands/ included)
# (la configuración anterior ya está copiada en backup-configs: commands/ incluido)
CMD_ORIGEN="$SCRIPT_DIR/ia-cortex.md"
[[ -f $CMD_ORIGEN ]] || CMD_ORIGEN="$CORTEX/scripts/ia-cortex.md"
if [[ -f $CMD_ORIGEN ]]; then
  DESTINOS=()
  [[ $HAY_CLAUDE == si ]]   && DESTINOS+=("$CLAUDE_DIR/commands")
  [[ $HAY_OPENCODE == si ]] && DESTINOS+=("$OPENCODE_DIR/commands")
  for d in "${DESTINOS[@]}"; do
    if [[ -f $d/ia-cortex.md ]] && ! grep -q 'ia-cortex:comando' "$d/ia-cortex.md"; then
      c_warn "$(t "Ya hay un $d/ia-cortex.md que no es de ia-cortex: no se toca." "There is already a $d/ia-cortex.md that is not from ia-cortex: left untouched.")"
      continue
    fi
    mkdir -p "$d"
    cp -f "$CMD_ORIGEN" "$d/ia-cortex.md"
    c_ok "$(t "Comando /ia-cortex instalado en $d" "/ia-cortex command installed in $d")"
  done
else
  c_warn "$(t "No encuentro ia-cortex.md junto al instalador: no se instala el comando /ia-cortex" "ia-cortex.md not found next to the installer: the /ia-cortex command is not installed")"
fi

# --- 7. OpenCode: "instructions" ----------------------------------------------------
if [[ $HAY_OPENCODE == si ]]; then
  NUEVAS=("$CORTEX/INSTRUCTIONS.md" "$CORTEX/MY-RULES.md" "$CORTEX/INDEX.md")
  if [[ $OC_EDITABLE == no ]]; then
    echo
    c_warn "$(t "OpenCode: no se ha tocado ($OC_MOTIVO)." "OpenCode: not touched ($OC_MOTIVO).")"
    c_warn "$(t "Anade esto a \"instructions\" (una lista) en tu fichero de configuracion:" "Add this to \"instructions\" (a list) in your config file:")"
    printf '    "%s",\n' "${NUEVAS[@]}"
  else
    mkdir -p "$OPENCODE_DIR"
    [[ -f $OPENCODE_JSON ]] || echo '{"$schema":"https://opencode.ai/config.json"}' > "$OPENCODE_JSON"
    TMP="$(mktemp)"
    jq --arg viejo "${RUTA_ANTERIOR:-__ninguna__}" --arg cortex "$CORTEX" \
       --argjson nuevas "$(printf '%s\n' "${NUEVAS[@]}" | jq -R . | jq -s .)" '
      .instructions = (
        ((.instructions // []) | map(select(
            (startswith($viejo + "/") or (. as $x | $nuevas | index($x) != null)
             or (startswith($cortex + "/") and test("/(INSTRUCCIONES|INDICE|MIS-NORMAS|GUIA)\\.md$"))) | not)))
        + $nuevas
      )' "$OPENCODE_JSON" > "$TMP"
    cat "$TMP" > "$OPENCODE_JSON"; rm -f "$TMP"
    c_ok "$(t "OpenCode: cortex anadido a instructions en opencode.json" "OpenCode: cortex added to instructions in opencode.json")"
  fi
fi

# --- 8. save config / guardar configuración ---------------------------------------
mkdir -p "$CONF_DIR"
guardar_conf() {   # guardar_conf KEY/CLAVE value/valor  (replaces or adds the line / sustituye o añade la línea)
  local tmp; tmp="$(mktemp)"
  [[ -f $CONF_FILE ]] && grep -v "^$1=" "$CONF_FILE" > "$tmp" || true
  echo "$1=$2" >> "$tmp"
  cat "$tmp" > "$CONF_FILE"; rm -f "$tmp"
}
leer_conf() { [[ -f $CONF_FILE ]] && sed -n "s/^$1=//p" "$CONF_FILE" || true; }
guardar_conf CORTEX_DIR "$CORTEX"
guardar_conf VERSION "$VERSION"
# default target of "/ia-cortex rules add" (my-rules | claude)
# destino por defecto de "/ia-cortex rules add" (my-rules | claude)
[[ -n "$(leer_conf RULES_TARGET)" ]] || guardar_conf RULES_TARGET my-rules
# size limit of backup-configs/ in MB
# límite de tamaño de backup-configs/ en MB
[[ -n "$(leer_conf BACKUP_MAX_MB)" ]] || guardar_conf BACKUP_MAX_MB 50
# language of the content the AI writes (en, es, ...)
# idioma del contenido que escribe la IA (en, es, ...)
[[ -n "$(leer_conf CONTENT_LANG)" ]] || guardar_conf CONTENT_LANG "$CONTENT_LANG"
# official repo for "update" (only its vX.Y.Z tags are used)
# repo oficial para "update" (solo se usan sus etiquetas vX.Y.Z)
[[ -n "$(leer_conf REPO_URL)" ]] || guardar_conf REPO_URL "https://github.com/xoseng/ia-cortex.git"

# pre-push hook: checks the commits about to be pushed for secrets
# hook pre-push: revisa secretos en los commits que se van a subir
instalar_hook() {
  local hook="$CORTEX/.git/hooks/pre-push"
  if [[ -f $hook ]] && ! grep -q '^# ia-cortex pre-push' "$hook"; then
    c_warn "$(t "Ya hay un hook pre-push que no es de ia-cortex: no se toca ($hook)." "There is already a pre-push hook that is not from ia-cortex: left untouched ($hook).")"
    return 0
  fi
  cat > "$hook" <<'HOOK'
#!/usr/bin/env bash
# ia-cortex pre-push: checks the commits about to be pushed for secrets.
# If it is a false positive: git push --no-verify
# Revisa secretos en los commits que se van a subir.
# Si es un falso positivo: git push --no-verify
# hook-version: 2
set -u
IDIOMA=en; case "${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}" in es*) IDIOMA=es ;; esac
t() { if [[ $IDIOMA == es ]]; then printf '%s' "$1"; else printf '%s' "$2"; fi; }
PATRONES='-----BEGIN [A-Z ]*PRIVATE KEY-----|ghp_[A-Za-z0-9]{36}|github_pat_[A-Za-z0-9_]{20,}|sk-ant-[A-Za-z0-9_-]{20,}|AKIA[0-9A-Z]{16}|(password|passwd|pwd|secret|token|api[_-]?key)["'"'"']?[[:space:]]*[:=][[:space:]]*["'"'"']?[^[:space:]"'"'"']{6,}'
fallo=0
while read -r lref lsha rref rsha; do
  [[ $lsha =~ ^0+$ ]] && continue                     # branch deletion / borrado de rama
  if [[ $rsha =~ ^0+$ ]]; then rango="$lsha"; else rango="$rsha..$lsha"; fi
  # The remote commit may not exist here (e.g. after a forced push elsewhere):
  # then the whole local history is checked instead of skipping the check.
  # El commit remoto puede no existir aquí (p. ej. tras un push forzado desde
  # otro equipo): entonces se revisa todo el historial local en vez de saltarlo.
  if [[ $rango == *..* ]] && ! git cat-file -e "$rsha^{commit}" 2>/dev/null; then
    echo "$(t "ia-cortex: el commit remoto ${rsha:0:7} no esta en este equipo: se revisa todo el historial." "ia-cortex: remote commit ${rsha:0:7} is not on this machine: checking the whole history.")" >&2
    rango="$lsha"
  fi
  if command -v gitleaks >/dev/null; then
    gitleaks git --no-banner --redact --log-opts="$rango" . || fallo=1
  else
    # If git log fails, the push is blocked: never let it through unchecked.
    # Si git log falla, se bloquea el push: nunca se deja pasar sin revisar.
    if ! cambios="$(git log -p --no-color "$rango" 2>&1)"; then
      echo "$(t "ia-cortex: no se han podido leer los commits ($rango):" "ia-cortex: could not read the commits ($rango):")" >&2
      echo "$cambios" >&2; fallo=1; continue
    fi
    if grep '^+' <<<"$cambios" | grep -nEi -- "$PATRONES"; then fallo=1; fi
  fi
done
if (( fallo )); then
  echo "$(t "ia-cortex: PUSH BLOQUEADO. Posibles secretos en los commits de arriba." "ia-cortex: PUSH BLOCKED. Possible secrets in the commits above.")" >&2
  echo "$(t "Quitalos (y del historial) antes de subir. Si es un falso positivo: git push --no-verify" "Remove them (also from history) before pushing. If it is a false positive: git push --no-verify")" >&2
  exit 1
fi
if command -v gitleaks >/dev/null; then
  echo "$(t "ia-cortex: gitleaks no ha encontrado secretos (no es una garantia absoluta)." "ia-cortex: gitleaks found no secrets (not an absolute guarantee).")" >&2
else
  echo "$(t "ia-cortex: revision basica sin secretos detectados. NO es una garantia." "ia-cortex: basic check found no secrets. It is NOT a guarantee.")" >&2
  echo "$(t "Para una revision mas completa instala gitleaks (Arch: sudo pacman -S gitleaks)." "For a more thorough check install gitleaks (Arch: sudo pacman -S gitleaks).")" >&2
fi
exit 0
HOOK
  chmod +x "$hook"
  c_ok "$(t "Hook pre-push de secretos instalado" "Secrets pre-push hook installed")"
}

# --- 9. git ------------------------------------------------------------------------
echo
if preguntar_sn "$(t "Usar git en el cortex (historial y sincronizacion)?" "Use git in the cortex (history and sync)?")" N; then
  command -v git >/dev/null || { c_err "$(t "git no esta instalado." "git is not installed.")"; exit 1; }
  if [[ -z "$(git config --global user.name || true)" ]]; then
    c_err "$(t "git no tiene user.name configurado. Configuralo y vuelve a ejecutar:" "git has no user.name set. Set it and run again:")"
    echo "$(t "    git config --global user.name \"Tu Nombre\"" "    git config --global user.name \"Your Name\"")"
    echo "$(t "    git config --global user.email \"tu@correo\"" "    git config --global user.email \"you@example.com\"")"
    exit 1
  fi
  if [[ ! -d $CORTEX/.git ]]; then
    git -C "$CORTEX" init -q && git -C "$CORTEX" symbolic-ref HEAD refs/heads/main   # works with any git / vale para cualquier git
  fi
  instalar_hook

  # backup-configs: pushed or not (default: not); the choice is saved
  # backup-configs: se sube o no (por defecto no); la elección se guarda
  SYNC_BACKUPS="$(leer_conf SYNC_BACKUPS)"
  if [[ -z $SYNC_BACKUPS ]]; then
    if preguntar_sn "$(t "Subir tambien backup-configs/ a git? (copias de configuracion)" "Also push backup-configs/ to git? (config backups)")" N; then
      SYNC_BACKUPS=si; else SYNC_BACKUPS=no; fi
    if [[ $SYNC_BACKUPS == si ]]; then
      nf=$(find "$CORTEX/backup-configs" -type f | wc -l)
      tam="$(du -sh "$CORTEX/backup-configs" | cut -f1)"
      c_warn "$(t "Se subirian a git $nf fichero(s) de backup-configs/ ($tam), y cada copia nueva despues." "This would push $nf file(s) of backup-configs/ ($tam) to git, and every new copy afterwards.")"
      c_warn "$(t "Pueden llevar datos de tu equipo (rutas, IPs, configuracion). Lo subido queda en el historial." "They may hold details of your machine (paths, IPs, config). Whatever is pushed stays in history.")"
      preguntar_sn "$(t "Seguro que quieres subirlos?" "Are you sure you want to push them?")" N || SYNC_BACKUPS=no
    fi
    guardar_conf SYNC_BACKUPS "$SYNC_BACKUPS"
  else
    c_info "$(t "backup-configs/ en git: $SYNC_BACKUPS (para cambiarlo: SYNC_BACKUPS en $CONF_FILE)" "backup-configs/ in git: $SYNC_BACKUPS (to change it: SYNC_BACKUPS in $CONF_FILE)")"
  fi
  GI="$CORTEX/.gitignore"
  if [[ $SYNC_BACKUPS == no ]]; then
    grep -qxF 'backup-configs/' "$GI" 2>/dev/null || printf '\n# copias de configuracion: solo en local\nbackup-configs/\n' >> "$GI"
    if [[ -n "$(git -C "$CORTEX" ls-files backup-configs)" ]]; then
      git -C "$CORTEX" rm -r -q --cached backup-configs
      c_warn "$(t "backup-configs/ deja de estar en git (sigue en disco). Ojo: lo ya subido sigue en el historial." "backup-configs/ is no longer in git (still on disk). Note: what was already pushed stays in history.")"
    fi
  else
    if grep -qxF 'backup-configs/' "$GI" 2>/dev/null; then
      TMP="$(mktemp)"; grep -vxF -e 'backup-configs/' -e '# copias de configuracion: solo en local' "$GI" > "$TMP" || true
      cat "$TMP" > "$GI"; rm -f "$TMP"
    fi
  fi

  git -C "$CORTEX" add -A
  if ! git -C "$CORTEX" diff --cached --quiet; then
    echo
    c_info "$(t "Cambios que entrarian en el commit:" "Changes that would go into the commit:")"
    git -C "$CORTEX" -c color.status=never status --short | head -n 30 | sed 's/^/    /'
    n=$(git -C "$CORTEX" status --short | wc -l); (( n > 30 )) && echo "$(t "    ... y $((n - 30)) mas" "    ... and $((n - 30)) more")"
    if preguntar_sn "$(t "Hacer el commit?" "Make the commit?")" N; then
      git -C "$CORTEX" commit -q -m "ia-cortex: instalacion/actualizacion $FECHA"
      c_ok "$(t "Commit hecho" "Commit done")"
    else
      git -C "$CORTEX" reset -q
      c_warn "$(t "Sin commit: los cambios quedan pendientes (git -C \"$CORTEX\" status)" "No commit: changes remain pending (git -C \"$CORTEX\" status)")"
    fi
  else
    c_info "$(t "Nada nuevo que commitear" "Nothing new to commit")"
  fi

  if ! git -C "$CORTEX" remote get-url origin >/dev/null 2>&1; then
    if preguntar_sn "$(t "Crear repo PRIVADO en GitHub y subirlo (gh)?" "Create a PRIVATE GitHub repo and push it (gh)?")" N; then
      command -v gh >/dev/null || { c_err "$(t "gh no esta instalado." "gh is not installed.")"; exit 1; }
      if ! gh auth status >/dev/null 2>&1; then
        c_err "$(t "gh no tiene sesion iniciada en GitHub. Ejecuta: gh auth login" "gh is not logged in to GitHub. Run: gh auth login")"
        c_warn "$(t "No se ha creado el repo. Vuelve a ejecutar el instalador despues." "The repo was not created. Run the installer again afterwards.")"
        exit 0
      fi
      if ! git -C "$CORTEX" rev-parse -q --verify HEAD >/dev/null; then
        c_warn "$(t "El cortex no tiene ningun commit todavia: no se crea el repo." "The cortex has no commit yet: the repo is not created.")"
        exit 0
      fi
      echo
      c_info "$(t "Revisando secretos en todo el historial antes de crear el repo..." "Checking secrets in the whole history before creating the repo...")"
      if ! ( cd "$CORTEX" && echo "refs/heads/main $(git rev-parse HEAD) refs/heads/main 0000000000000000000000000000000000000000" \
             | .git/hooks/pre-push ); then
        c_warn "$(t "No se ha creado el repo. Revisa lo de arriba y vuelve a ejecutar." "The repo was not created. Check the output above and run again.")"
        exit 0
      fi
      REPO=""
      while [[ -z $REPO ]]; do
        read -r -p "$(t "Nombre del repo privado en GitHub: " "Private GitHub repo name: ")" REPO || exit 1
      done
      gh repo create "$REPO" --private --source="$CORTEX" --remote=origin --push
      c_ok "$(t "Subido a GitHub como $REPO (privado)." "Pushed to GitHub as $REPO (private).")"
    fi
  else
    ORIG="$(git -C "$CORTEX" remote get-url origin)"
    c_info "$(t "Ya tiene remoto: $ORIG. Para sincronizar: scripts/sync.sh" "Remote already set: $ORIG. To sync: scripts/sync.sh")"
  fi
fi

echo
c_ok "$(t "Listo. Comprueba en Claude Code con /context que aparecen INSTRUCTIONS.md, MY-RULES.md e INDEX.md." "Done. Check in Claude Code with /context that INSTRUCTIONS.md, MY-RULES.md and INDEX.md are listed.")"
echo "$(t "En Claude Code u OpenCode escribe /ia-cortex para ver los comandos (ej.: /ia-cortex topics)." "In Claude Code or OpenCode type /ia-cortex to see the commands (e.g.: /ia-cortex topics).")"
