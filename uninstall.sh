#!/usr/bin/env bash
# ia-cortex - Shared Markdown memory for AI coding agents
# Copyright (C) 2026 Xosé Brais Noya García (@xoseng)
# Licensed under the GNU General Public License v3.0 or later.
# See the LICENSE file or <https://www.gnu.org/licenses/>.
# =============================================================================
#  uninstall.sh
#  Disconnects ia-cortex from Claude Code and OpenCode.
#  Desconecta ia-cortex de Claude Code y OpenCode.
#
#  - Removes the ia-cortex block from ~/.claude/CLAUDE.md (the rest is untouched).
#    Quita el bloque ia-cortex de ~/.claude/CLAUDE.md (el resto no se toca).
#  - Removes the cortex paths from "instructions" in opencode.json.
#    Quita las rutas del cortex de "instructions" en opencode.json.
#  - Deletes ~/.config/ia-cortex (only ia-cortex settings: path, version, language...).
#    Borra ~/.config/ia-cortex (solo los ajustes de ia-cortex: ruta, versión, idioma...).
#  - NEVER deletes the cortex folder: your notes and backups stay.
#    NUNCA borra la carpeta del cortex: tus notas y backups se quedan.
#  - Before changing anything it makes a backup and waits for your OK.
#    Antes de cambiar nada guarda copia y espera tu OK.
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

VERSION="3.0.0"
CONF_DIR="$HOME/.config/ia-cortex"
CONF_FILE="$CONF_DIR/config"
FECHA="$(date +%Y-%m-%d_%H%M%S)"

CLAUDE_MD="$HOME/.claude/CLAUDE.md"
OPENCODE_JSON="$HOME/.config/opencode/opencode.json"
OPENCODE_JSONC="$HOME/.config/opencode/opencode.jsonc"

MARCA_INI="<!-- ia-cortex:inicio -->"
MARCA_FIN="<!-- ia-cortex:fin -->"

c_ok()   { printf '\e[32m%s\e[0m\n' "$*"; }
c_info() { printf '\e[36m%s\e[0m\n' "$*"; }
c_warn() { printf '\e[33m%s\e[0m\n' "$*"; }
c_err()  { printf '\e[31m%s\e[0m\n' "$*" >&2; }

preguntar_sn() {
  local r
  read -r -p "$1 $(t '[s/N]' '[y/N]') " r || true
  [[ ${r:-N} =~ ^[sSyY]$ ]]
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

# --- cortex path / ruta del cortex ------------------------------------------------
CORTEX=""
[[ -f $CONF_FILE ]] && CORTEX="$(sed -n 's/^CORTEX_DIR=//p' "$CONF_FILE")"
if [[ -z $CORTEX ]]; then
  read -r -p "$(t "No encuentro la ruta guardada. Ruta del cortex [$HOME/ia-cortex]: " "Saved path not found. Cortex path [$HOME/ia-cortex]: ")" CORTEX || true
  CORTEX="${CORTEX:-$HOME/ia-cortex}"
fi
CORTEX="${CORTEX%/}"

# Where to keep the backups: in the cortex if it exists; otherwise in ~/.local/share
# Dónde guardar las copias: en el cortex si existe; si no, en ~/.local/share
if [[ -d $CORTEX ]]; then
  BK_BASE="$CORTEX/backup-configs"
else
  BK_BASE="$HOME/.local/share/ia-cortex-backups"
fi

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
mkdir -p "$BK_BASE"
preparar_backups "$BK_BASE"

# --- what to remove / qué hay que quitar ------------------------------------------
QUITA_CLAUDE=no
if [[ -f $CLAUDE_MD ]]; then
  validar_marcadores "$CLAUDE_MD" || QUITA_CLAUDE=si
fi

# OpenCode: paths of the current cortex and possible leftovers of old paths
# OpenCode: rutas del cortex actual y posibles restos de rutas antiguas
OC_MODO=nada          # nada (nothing) | jq (edited / se edita) | manual (edit by hand / hay que editar a mano)
OC_ACTUALES=(); OC_HUERFANAS=(); OC_MANUAL=""
es_ruta_cortex() { [[ $1 =~ /(INSTRUCTIONS|INDEX|MY-RULES|INSTRUCCIONES|INDICE|MIS-NORMAS)\.md$ ]]; }
if [[ -f $OPENCODE_JSON ]]; then
  if command -v jq >/dev/null && jq empty "$OPENCODE_JSON" 2>/dev/null \
     && [[ "$(jq -r '.instructions | type' "$OPENCODE_JSON")" == array ]]; then
    while IFS= read -r e; do
      x="${e/#\~/$HOME}"
      if   [[ $x == "$CORTEX/"* ]]; then OC_ACTUALES+=("$e")
      elif es_ruta_cortex "$x";     then OC_HUERFANAS+=("$e"); fi
    done < <(jq -r '.instructions[] | strings' "$OPENCODE_JSON")
    (( ${#OC_ACTUALES[@]} + ${#OC_HUERFANAS[@]} )) && OC_MODO=jq
  else
    # no jq, invalid JSON or "instructions" is not a list: not edited
    # sin jq, JSON inválido o "instructions" que no es una lista: no se edita
    OC_MANUAL="$(grep -nE '/(INSTRUCCIONES|INDICE|MIS-NORMAS)\.md' "$OPENCODE_JSON" || true)"
    [[ -n $OC_MANUAL ]] && OC_MODO=manual
  fi
fi
JSONC_MANUAL=""
[[ -f $OPENCODE_JSONC ]] && JSONC_MANUAL="$(grep -nE '/(INSTRUCCIONES|INDICE|MIS-NORMAS)\.md' "$OPENCODE_JSONC" || true)"

# --- plan ----------------------------------------------------------------------
echo
c_info "$(t "PLAN DE DESINSTALACION" "UNINSTALL PLAN")"
echo "$(t "  Cortex: $CORTEX  -> NO se borra" "  Cortex: $CORTEX  -> NOT deleted")"
echo "$(t "  Copias previas en: $BK_BASE/<ia>/$FECHA_BK/" "  Backups in: $BK_BASE/<ia>/$FECHA_BK/")"
echo
[[ $QUITA_CLAUDE == si ]] && echo "$(t "  - Quitar bloque ia-cortex de $CLAUDE_MD" "  - Remove the ia-cortex block from $CLAUDE_MD")" \
                          || echo "$(t "  - Claude: no hay bloque ia-cortex (nada que hacer)" "  - Claude: no ia-cortex block (nothing to do)")"
case $OC_MODO in
  jq)
    if (( ${#OC_ACTUALES[@]} )); then
      echo "$(t "  - Quitar de \"instructions\" en $OPENCODE_JSON:" "  - Remove from \"instructions\" in $OPENCODE_JSON:")"
      printf '      %s\n' "${OC_ACTUALES[@]}"
    fi
    if (( ${#OC_HUERFANAS[@]} )); then
      c_warn "$(t "  - Posibles restos de una ruta antigua del cortex (se preguntara aparte):" "  - Possible leftovers from an old cortex path (asked separately):")"
      printf '      %s\n' "${OC_HUERFANAS[@]}"
    fi ;;
  manual)
    c_warn "$(t "  - OpenCode: no se puede editar opencode.json automaticamente (falta jq, JSON" "  - OpenCode: opencode.json cannot be edited automatically (jq missing, invalid")"
    c_warn "$(t "    invalido o \"instructions\" no es una lista). Quita a mano estas lineas:" "    JSON or \"instructions\" is not a list). Remove these lines by hand:")"
    echo "$OC_MANUAL" | sed 's/^/      /' ;;
  *) echo "$(t "  - OpenCode: no hay rutas del cortex en opencode.json (nada que hacer)" "  - OpenCode: no cortex paths in opencode.json (nothing to do)")" ;;
esac
if [[ -n $JSONC_MANUAL ]]; then
  c_warn "$(t "  - Tienes opencode.jsonc (no se edita). Quita a mano estas lineas:" "  - You have opencode.jsonc (not edited). Remove these lines by hand:")"
  echo "$JSONC_MANUAL" | sed 's/^/      /'
fi
CMDS=()
for c in "$HOME/.claude/commands/ia-cortex.md" "$HOME/.config/opencode/commands/ia-cortex.md"; do
  [[ -f $c ]] && grep -q 'ia-cortex:comando' "$c" && CMDS+=("$c")
done
(( ${#CMDS[@]} )) && { echo "$(t "  - Quitar el comando /ia-cortex:" "  - Remove the /ia-cortex command:")"; printf '      %s\n' "${CMDS[@]}"; }
# global agents generated by ia-cortex (marker); your own agents are not touched
# agentes globales generados por ia-cortex (marcador); los tuyos no se tocan
AGS=()
for d in "$HOME/.claude/agents" "$HOME/.config/opencode/agents"; do
  [[ -d $d ]] || continue
  while IFS= read -r a; do AGS+=("$a"); done < <(grep -l '^<!-- ia-cortex:agent v' "$d"/*.md 2>/dev/null || true)
done
if (( ${#AGS[@]} )); then
  echo "$(t "  - Quitar los agentes globales generados por ia-cortex (los del cortex se quedan):" "  - Remove the global agents generated by ia-cortex (the cortex ones stay):")"
  printf '      %s\n' "${AGS[@]}"
fi
echo "$(t "  - Los agentes generados dentro de tus proyectos (.claude/agents, .opencode/agents) no se tocan:" "  - Agents generated inside your projects (.claude/agents, .opencode/agents) are not touched:")"
echo "$(t "    quitalos con scripts/agents.sh rm <nombre> --project <carpeta>" "    remove them with scripts/agents.sh rm <name> --project <folder>")"
[[ -d $CONF_DIR ]] && echo "$(t "  - Copiar y borrar $CONF_DIR (ruta y opciones guardadas)" "  - Back up and delete $CONF_DIR (saved path and options)")"

# Work not saved outside this machine: only a warning, nothing is blocked.
# (A local commit was once lost when deleting and reinstalling.)
# Trabajo no guardado fuera de este equipo: solo se avisa, no se bloquea nada.
# (Una vez se perdió un commit local al borrar y reinstalar.)
if [[ -d $CORTEX/.git ]] && command -v git >/dev/null; then
  SIN_COMMIT=$(git -C "$CORTEX" status --porcelain 2>/dev/null | wc -l)
  SIN_SUBIR=0
  RAMA="$(git -C "$CORTEX" symbolic-ref --short HEAD 2>/dev/null || true)"
  if git -C "$CORTEX" rev-parse -q --verify HEAD >/dev/null 2>&1; then
    if [[ -n $RAMA ]] && git -C "$CORTEX" rev-parse -q --verify "refs/remotes/origin/$RAMA" >/dev/null; then
      SIN_SUBIR=$(git -C "$CORTEX" rev-list --count "origin/$RAMA..HEAD")
    elif git -C "$CORTEX" remote get-url origin >/dev/null 2>&1; then
      SIN_SUBIR=$(git -C "$CORTEX" rev-list --count HEAD)
    fi
  fi
  if (( SIN_COMMIT + SIN_SUBIR > 0 )); then
    echo
    (( SIN_COMMIT )) && c_warn "$(t "  ATENCION: $SIN_COMMIT fichero(s) del cortex con cambios sin commit." "  WARNING: $SIN_COMMIT cortex file(s) with uncommitted changes.")"
    (( SIN_SUBIR )) && c_warn "$(t "  ATENCION: $SIN_SUBIR commit(s) sin subir a origin ($(git -C "$CORTEX" log --oneline "origin/$RAMA..HEAD" 2>/dev/null | head -3 | tr '\n' ' '))." "  WARNING: $SIN_SUBIR commit(s) not pushed to origin ($(git -C "$CORTEX" log --oneline "origin/$RAMA..HEAD" 2>/dev/null | head -3 | tr '\n' ' '))." )"
    c_warn "$(t "  Desinstalar no los borra, pero si luego borras la carpeta se pierden: haz antes scripts/sync.sh" "  Uninstalling does not delete them, but if you then delete the folder they are lost: run scripts/sync.sh first")"
  fi
fi
echo
if [[ $DRY_RUN == si ]]; then
  c_info "$(t "--dry-run: este es el plan. No se ha cambiado nada." "--dry-run: this is the plan. Nothing was changed.")"; exit 0
fi
preguntar_sn "$(t "Seguir?" "Continue?")" || { c_warn "$(t "Cancelado. No se ha cambiado nada." "Cancelled. Nothing was changed.")"; exit 0; }

QUITAR_OC=("${OC_ACTUALES[@]}")
if (( ${#OC_HUERFANAS[@]} )); then
  preguntar_sn "$(t "Quitar tambien las rutas antiguas de arriba?" "Also remove the old paths above?")" && QUITAR_OC+=("${OC_HUERFANAS[@]}")
fi

# --- Claude ----------------------------------------------------------------------
if [[ $QUITA_CLAUDE == si ]]; then
  backup_item claude "$CLAUDE_MD" >/dev/null
  TMP="$(mktemp)"
  INI="$MARCA_INI" FIN="$MARCA_FIN" awk '
    $0==ENVIRON["INI"] {salto=1; next}
    $0==ENVIRON["FIN"] {salto=0; next}
    !salto {print}' "$CLAUDE_MD" > "$TMP"
  # removes extra blank lines at the end (awk, portable)
  # quita líneas en blanco sobrantes al final (awk, portable)
  awk 'NF { for (i = 0; i < b; i++) print ""; b = 0; print; next } { b++ }' "$TMP" > "$CLAUDE_MD"
  rm -f "$TMP"
  c_ok "$(t "Claude: bloque ia-cortex quitado (copia en $BK_BASE/claude/$FECHA_BK/)" "Claude: ia-cortex block removed (backup in $BK_BASE/claude/$FECHA_BK/)")"
fi

# --- OpenCode ------------------------------------------------------------------
if (( ${#QUITAR_OC[@]} )); then
  backup_item opencode "$OPENCODE_JSON" >/dev/null
  TMP="$(mktemp)"
  jq --argjson q "$(printf '%s\n' "${QUITAR_OC[@]}" | jq -R . | jq -s .)" '
    .instructions = (.instructions | map(select(. as $x | $q | index($x) | not)))
    | if (.instructions | length) == 0 then del(.instructions) else . end
  ' "$OPENCODE_JSON" > "$TMP"
  cat "$TMP" > "$OPENCODE_JSON"; rm -f "$TMP"
  c_ok "$(t "OpenCode: ${#QUITAR_OC[@]} ruta(s) quitada(s) (copia en $BK_BASE/opencode/$FECHA_BK/)" "OpenCode: ${#QUITAR_OC[@]} path(s) removed (backup in $BK_BASE/opencode/$FECHA_BK/)")"
fi
[[ $OC_MODO == manual || -n $JSONC_MANUAL ]] && c_warn "$(t "OpenCode: recuerda quitar a mano las lineas indicadas en el plan." "OpenCode: remember to remove by hand the lines shown in the plan.")"

# --- /ia-cortex command / comando /ia-cortex --------------------------------------
for c in "${CMDS[@]}"; do
  ia="claude"; [[ $c == */opencode/* ]] && ia="opencode"
  backup_item "$ia" "$c" commands >/dev/null
  rm -f -- "$c"
  c_ok "$(t "Comando /ia-cortex quitado de $ia (copia en $BK_BASE/$ia/$FECHA_BK/commands/)" "/ia-cortex command removed from $ia (backup in $BK_BASE/$ia/$FECHA_BK/commands/)")"
done

# --- generated global agents / agentes globales generados ------------------------
for a in "${AGS[@]}"; do
  ia="claude"; [[ $a == */opencode/* ]] && ia="opencode"
  backup_item "$ia" "$a" agents >/dev/null
  rm -f -- "$a"
  c_ok "$(t "Agente quitado: $a (copia en $BK_BASE/$ia/$FECHA_BK/agents/)" "Agent removed: $a (backup in $BK_BASE/$ia/$FECHA_BK/agents/)")"
done

# --- own config / config propia ---------------------------------------------------
if [[ -d $CONF_DIR ]]; then
  backup_item ia-cortex "$CONF_FILE" >/dev/null
  rm -r -- "$CONF_DIR"
  c_ok "$(t "Borrado $CONF_DIR (copia en $BK_BASE/ia-cortex/$FECHA_BK/)" "Deleted $CONF_DIR (backup in $BK_BASE/ia-cortex/$FECHA_BK/)")"
fi

podar_backups
find "$BK_BASE" -mindepth 1 -type d -empty -delete 2>/dev/null || true

echo
c_ok "$(t "Desinstalado. La carpeta $CORTEX sigue intacta." "Uninstalled. The folder $CORTEX is untouched.")"
echo "$(t "Para volver a conectarlo: ./install.sh" "To connect it again: ./install.sh")"
