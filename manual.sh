#!/usr/bin/env bash
# ia-cortex - Shared Markdown memory for AI coding agents
# Copyright (C) 2026 Xosé Brais Noya García (@xoseng)
# Licensed under the GNU General Public License v3.0 or later.
# See the LICENSE file or <https://www.gnu.org/licenses/>.
# =============================================================================
#  manual.sh
#  Opens the ia-cortex manual: in the terminal with glow if installed,
#  otherwise with less; --web opens it on GitHub, for the installed version.
#  Abre el manual de ia-cortex: en la terminal con glow si está instalado,
#  si no con less; --web lo abre en GitHub, de la versión instalada.
#
#  - Usage / uso: ./manual.sh [--lang es|en] [--web]
#  - ONLY READS: it changes nothing. The manual is never loaded into an AI
#    session (0 tokens).
#    SOLO LEE: no cambia nada. El manual nunca se carga en una sesión de IA
#    (0 tokens).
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
t() { if [[ $IDIOMA == es ]]; then printf '%s' "$1"; else printf '%s' "$2"; fi; }

VERSION="3.0.0"
CONF_FILE="$HOME/.config/ia-cortex/config"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
leer_conf() { [[ -f $CONF_FILE ]] && sed -n "s/^$1=//p" "$CONF_FILE" | tail -1 || true; }

FICHERO="MANUAL.md"; [[ $IDIOMA == es ]] && FICHERO="MANUAL.es.md"

if [[ ${1:-} == --web ]]; then
  # GitHub page of the installed version (its tag), not of main
  # página de GitHub de la versión instalada (su etiqueta), no de main
  ver="$(leer_conf VERSION)"; ver="${ver:-$VERSION}"
  repo="$(leer_conf REPO_URL)"; repo="${repo:-https://github.com/xoseng/ia-cortex.git}"
  repo="${repo%.git}"; repo="${repo/#git@github.com:/https://github.com/}"
  url="$repo/blob/v$ver/docs/$FICHERO"
  if command -v xdg-open >/dev/null; then
    xdg-open "$url" >/dev/null 2>&1 &
    echo "$(t "Abriendo $url" "Opening $url")"
  else
    echo "$(t "No hay xdg-open. Abre esta direccion en el navegador:" "xdg-open not found. Open this address in your browser:")"
    echo "  $url"
  fi
  exit 0
fi

# the manual is next to this script (cortex: scripts/docs/; repo: docs/)
# el manual está junto a este script (cortex: scripts/docs/; repo: docs/)
MANUAL="$SCRIPT_DIR/docs/$FICHERO"
[[ -f $MANUAL ]] || { echo "$(t "No encuentro $MANUAL (vuelve a ejecutar el instalador, o usa --web)" "$MANUAL not found (run the installer again, or use --web)")" >&2; exit 1; }
if [[ ! -t 1 ]]; then cat "$MANUAL"           # not a terminal: plain text / sin terminal: texto tal cual
elif command -v glow >/dev/null; then glow -p "$MANUAL"
else less -R "$MANUAL"; fi
