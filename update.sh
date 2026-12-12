#!/usr/bin/env bash
# ia-cortex - Shared Markdown memory for AI coding agents
# Copyright (C) 2026 Xosé Brais Noya García (@xoseng)
# Licensed under the GNU General Public License v3.0 or later.
# See the LICENSE file or <https://www.gnu.org/licenses/>.
# =============================================================================
#  update.sh
#  Shows the installed and the latest published version of ia-cortex, and
#  updates to the latest one.
#  Muestra la versión instalada y la última publicada de ia-cortex, y
#  actualiza a la última.
#
#  - Usage / uso:  ./update.sh version   (only looks / solo mira)
#                  ./update.sh update    (or no argument / o sin argumento)
#  - Only published tags (vX.Y.Z), never the main branch.
#    Solo etiquetas publicadas (vX.Y.Z), nunca la rama main.
#  - The download goes to a temporary folder that is always deleted, even if
#    something fails. The new install.sh shows its plan and waits for your OK.
#    La descarga va a una carpeta temporal que se borra siempre, aunque algo
#    falle. El install.sh nuevo enseña su plan y espera tu OK.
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
REPO_DEFECTO="https://github.com/xoseng/ia-cortex.git"

c_ok()   { printf '\e[32m%s\e[0m\n' "$*"; }
c_info() { printf '\e[36m%s\e[0m\n' "$*"; }
c_warn() { printf '\e[33m%s\e[0m\n' "$*"; }
c_err()  { printf '\e[31m%s\e[0m\n' "$*" >&2; }
preguntar_sn() { local r; read -r -p "$1 $(t '[s/N]' '[y/N]') " r || true; [[ ${r:-N} =~ ^[sSyY]$ ]]; }
leer_conf() { [[ -f $CONF_FILE ]] && sed -n "s/^$1=//p" "$CONF_FILE" | tail -1 || true; }

ORDEN="${1:-update}"
case "$ORDEN" in
  version|versión) ORDEN=version ;;
  update|actualizar) ORDEN=update ;;
  -h|--help|help|ayuda)
    echo "$(t "Uso: $0 [--lang es|en] version|update" "Usage: $0 [--lang es|en] version|update")"; exit 0 ;;
  *) c_err "$(t "Orden desconocida: $ORDEN (usa version o update)" "Unknown command: $ORDEN (use version or update)")"; exit 1 ;;
esac

command -v git >/dev/null || { c_err "$(t "git no esta instalado." "git is not installed.")"; exit 1; }
REPO="$(leer_conf REPO_URL)"; REPO="${REPO:-$REPO_DEFECTO}"
INSTALADA="$(leer_conf VERSION)"

# --- latest published version / última versión publicada ------------------------
# Only tags vX.Y.Z (no "-rc" or similar), compared as versions, without downloading.
# Solo etiquetas vX.Y.Z (sin "-rc" ni similares), comparadas como versiones, sin descargar.
if ! ETIQUETAS="$(git ls-remote --tags --refs "$REPO" 2>/dev/null)"; then
  c_err "$(t "No se puede consultar $REPO (¿sin red?). No se ha cambiado nada." "Cannot reach $REPO (no network?). Nothing was changed.")"
  exit 1
fi
ULTIMA="$(sed -n 's#.*refs/tags/v\([0-9]*\.[0-9]*\.[0-9]*\)$#\1#p' <<<"$ETIQUETAS" | sort -V | tail -1)"
[[ -n $ULTIMA ]] || { c_err "$(t "$REPO no tiene versiones publicadas (etiquetas vX.Y.Z)." "$REPO has no published versions (vX.Y.Z tags).")"; exit 1; }

# es_mas_nueva A B -> 0 if A is newer than B / 0 si A es más nueva que B
es_mas_nueva() { [[ $1 != "$2" && "$(printf '%s\n' "$1" "$2" | sort -V | tail -1)" == "$1" ]]; }

echo "$(t "  Instalada : ${INSTALADA:-desconocida (no hay $CONF_FILE)}" "  Installed : ${INSTALADA:-unknown (no $CONF_FILE)}")"
echo "$(t "  Publicada : $ULTIMA  ($REPO)" "  Published : $ULTIMA  ($REPO)")"
if [[ -z $INSTALADA ]] || es_mas_nueva "$ULTIMA" "$INSTALADA"; then
  c_warn "$(t "  Hay una version nueva: $ULTIMA (para actualizar: /ia-cortex update o scripts/update.sh)" "  A new version is available: $ULTIMA (to update: /ia-cortex update or scripts/update.sh)")"
  NUEVA=si
elif es_mas_nueva "$INSTALADA" "$ULTIMA"; then
  c_info "$(t "  La instalada es mas nueva que la ultima publicada: no hay nada que actualizar." "  The installed version is newer than the latest published one: nothing to update.")"
  NUEVA=no
else
  c_ok "$(t "  Estas al dia." "  You are up to date.")"
  NUEVA=no
fi
[[ $ORDEN == version || $NUEVA == no ]] && exit 0

# --- download to a temporary folder / descarga a una carpeta temporal --------------
# The trap deletes it on any exit: success, error or Ctrl+C.
# El trap la borra al salir de cualquier forma: bien, con error o con Ctrl+C.
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
trap 'exit 130' INT TERM
echo
c_info "$(t "Descargando v$ULTIMA en una carpeta temporal..." "Downloading v$ULTIMA to a temporary folder...")"
if ! git -c advice.detachedHead=false clone -q --depth 1 --branch "v$ULTIMA" "$REPO" "$TMP/ia-cortex"; then
  c_err "$(t "No se ha podido descargar v$ULTIMA. No se ha cambiado nada." "Could not download v$ULTIMA. Nothing was changed.")"
  exit 1
fi
NUEVO="$TMP/ia-cortex"
VER_DESCARGA="$(sed -n 's/^VERSION="\(.*\)"/\1/p' "$NUEVO/install.sh" 2>/dev/null | head -1)"
if [[ ! -f $NUEVO/install.sh || $VER_DESCARGA != "$ULTIMA" ]]; then
  c_err "$(t "La descarga no parece la v$ULTIMA de ia-cortex (install.sh dice '${VER_DESCARGA:-nada}'). No se ha cambiado nada." "The download does not look like ia-cortex v$ULTIMA (install.sh says '${VER_DESCARGA:-nothing}'). Nothing was changed.")"
  exit 1
fi

# --- what changes / qué cambia -----------------------------------------------------
# Sections of CHANGELOG(.es).md newer than the installed version.
# Secciones de CHANGELOG(.es).md más nuevas que la versión instalada.
CL="$NUEVO/CHANGELOG.md"; [[ $IDIOMA == es && -f $NUEVO/CHANGELOG.es.md ]] && CL="$NUEVO/CHANGELOG.es.md"
echo
c_info "$(t "De ${INSTALADA:-?} a $ULTIMA. Cambios:" "From ${INSTALADA:-?} to $ULTIMA. Changes:")"
if [[ -f $CL ]]; then
  DESDE="${INSTALADA:-0.0.0}" awk '
    function nueva(a, b,   x, y, i, n) {   # 1 if version a > b / 1 si la versión a > b
      split(a, x, "."); split(b, y, ".")
      for (i = 1; i <= 3; i++) { if (x[i] + 0 > y[i] + 0) return 1; if (x[i] + 0 < y[i] + 0) return 0 }
      return 0
    }
    /^## v[0-9]/ { v = $2; sub(/^v/, "", v); mostrar = nueva(v, ENVIRON["DESDE"]) }
    mostrar { print "    " $0 }' "$CL"
else
  echo "$(t "    (esta version no trae CHANGELOG)" "    (this version has no CHANGELOG)")"
fi
echo
preguntar_sn "$(t "Lanzar el instalador de la v$ULTIMA? (te ensenara su plan antes de cambiar nada)" "Run the v$ULTIMA installer? (it will show its plan before changing anything)")" \
  || { c_warn "$(t "Cancelado. No se ha cambiado nada." "Cancelled. Nothing was changed.")"; exit 0; }

# --- run the new installer / lanzar el instalador nuevo ---------------------------
# It copies itself and the other scripts into <cortex>/scripts/.
# Se copia a sí mismo y al resto de scripts en <cortex>/scripts/.
rc=0
bash "$NUEVO/install.sh" --lang "$IDIOMA" || rc=$?
(( rc == 0 )) || c_err "$(t "El instalador ha terminado con error ($rc)." "The installer ended with an error ($rc).")"
exit "$rc"
