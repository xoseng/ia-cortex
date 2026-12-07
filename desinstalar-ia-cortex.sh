#!/usr/bin/env bash
# =============================================================================
#  desinstalar-ia-cortex.sh
#  Desconecta ia-cortex de Claude Code y OpenCode.
#
#  - Quita el bloque ia-cortex de ~/.claude/CLAUDE.md (el resto no se toca).
#  - Quita las rutas del cortex de "instructions" en opencode.json.
#  - Borra ~/.config/ia-cortex (solo guarda la ruta).
#  - NUNCA borra la carpeta del cortex: tus notas y backups se quedan.
#  - Antes de cambiar nada guarda copia y espera tu OK.
# =============================================================================
set -euo pipefail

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
  read -r -p "$1 [s/N] " r || true
  [[ ${r:-N} =~ ^[sSyY]$ ]]
}

# --- ruta del cortex -----------------------------------------------------------
CORTEX=""
[[ -f $CONF_FILE ]] && CORTEX="$(sed -n 's/^CORTEX_DIR=//p' "$CONF_FILE")"
if [[ -z $CORTEX ]]; then
  read -r -p "No encuentro la ruta guardada. Ruta del cortex [/mnt/work/ia-cortex]: " CORTEX || true
  CORTEX="${CORTEX:-/mnt/work/ia-cortex}"
fi
CORTEX="${CORTEX%/}"

# Donde guardar las copias: en el cortex si existe; si no, en ~/.local/share
if [[ -d $CORTEX ]]; then
  BK_BASE="$CORTEX/backup-configs"
else
  BK_BASE="$HOME/.local/share/ia-cortex-backups"
fi

# --- que hay que quitar --------------------------------------------------------
QUITA_CLAUDE=no
[[ -f $CLAUDE_MD ]] && grep -qF "$MARCA_INI" "$CLAUDE_MD" && QUITA_CLAUDE=si

QUITA_OPENCODE=no
if [[ -f $OPENCODE_JSON ]] && command -v jq >/dev/null; then
  jq -e --arg p "$CORTEX/" '(.instructions // []) | any(startswith($p))' \
     "$OPENCODE_JSON" >/dev/null 2>&1 && QUITA_OPENCODE=si
fi

# --- plan ----------------------------------------------------------------------
echo
c_info "PLAN DE DESINSTALACION"
echo "  Cortex: $CORTEX  -> NO se borra"
echo "  Copias previas en: $BK_BASE/<ia>/$FECHA/"
echo
[[ $QUITA_CLAUDE == si ]]   && echo "  - Quitar bloque ia-cortex de $CLAUDE_MD" \
                            || echo "  - Claude: no hay bloque ia-cortex (nada que hacer)"
[[ $QUITA_OPENCODE == si ]] && echo "  - Quitar rutas del cortex de \"instructions\" en $OPENCODE_JSON" \
                            || echo "  - OpenCode: no hay rutas del cortex en opencode.json (nada que hacer)"
[[ -f $OPENCODE_JSONC ]]    && c_warn "  - Tienes opencode.jsonc: revisa a mano \"instructions\" y quita las rutas de $CORTEX"
[[ -d $CONF_DIR ]]          && echo "  - Borrar $CONF_DIR (solo guarda la ruta)"
echo
preguntar_sn "Seguir?" || { c_warn "Cancelado. No se ha cambiado nada."; exit 0; }

# --- Claude ----------------------------------------------------------------------
if [[ $QUITA_CLAUDE == si ]]; then
  mkdir -p "$BK_BASE/claude/$FECHA"
  cp -a "$CLAUDE_MD" "$BK_BASE/claude/$FECHA/"
  TMP="$(mktemp)"
  awk -v ini="$MARCA_INI" -v fin="$MARCA_FIN" '
    $0==ini {salto=1; next}
    $0==fin {salto=0; next}
    !salto {print}' "$CLAUDE_MD" > "$TMP"
  # quita lineas en blanco sobrantes al final
  sed -e :a -e '/^\n*$/{$d;N;ba' -e '}' "$TMP" > "$CLAUDE_MD"
  rm -f "$TMP"
  c_ok "Claude: bloque ia-cortex quitado (copia en $BK_BASE/claude/$FECHA/)"
fi

# --- OpenCode ------------------------------------------------------------------
if [[ $QUITA_OPENCODE == si ]]; then
  mkdir -p "$BK_BASE/opencode/$FECHA"
  cp -a "$OPENCODE_JSON" "$BK_BASE/opencode/$FECHA/"
  TMP="$(mktemp)"
  jq --arg p "$CORTEX/" '
    .instructions = ((.instructions // []) | map(select(startswith($p) | not)))
    | if (.instructions | length) == 0 then del(.instructions) else . end
  ' "$OPENCODE_JSON" > "$TMP"
  cat "$TMP" > "$OPENCODE_JSON"; rm -f "$TMP"
  c_ok "OpenCode: rutas del cortex quitadas (copia en $BK_BASE/opencode/$FECHA/)"
fi

# --- config propia -----------------------------------------------------------------
[[ -d $CONF_DIR ]] && rm -r -- "$CONF_DIR" && c_ok "Borrado $CONF_DIR"

echo
c_ok "Desinstalado. La carpeta $CORTEX sigue intacta."
echo "Para volver a conectarlo: ./instalar-ia-cortex.sh"
