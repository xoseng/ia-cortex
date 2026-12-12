#!/usr/bin/env bash
# ia-cortex - Shared Markdown memory for AI coding agents
# Copyright (C) 2026 Xosé Brais Noya García (@xoseng)
# Licensed under the GNU General Public License v3.0 or later.
# See the LICENSE file or <https://www.gnu.org/licenses/>.
# =============================================================================
#  scan.sh
#  Looks for secrets and sensitive data in files before sharing them
#  (/ia-cortex export). ONLY READS: it changes nothing.
#  Busca secretos y datos sensibles en ficheros antes de compartirlos
#  (/ia-cortex export). SOLO LEE: no cambia nada.
#
#  - Usage / uso: ./scan.sh <folder or file/carpeta o fichero>...
#  - Secrets (keys, tokens, passwords): with gitleaks if installed, otherwise
#    the same patterns as the pre-push hook. Exit code 1.
#    Secretos (claves, tokens, contraseñas): con gitleaks si está instalado; si
#    no, los mismos patrones que el hook pre-push. Código de salida 1.
#  - Sensitive data (private IPs, e-mails, home paths): only a warning, to
#    review by hand. Exit code 0 if there are no secrets.
#    Datos sensibles (IPs privadas, correos, rutas de usuario): solo aviso,
#    para revisarlo a mano. Código 0 si no hay secretos.
# =============================================================================
set -uo pipefail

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
c_ok()   { printf '\e[32m%s\e[0m\n' "$*"; }
c_warn() { printf '\e[33m%s\e[0m\n' "$*"; }
c_err()  { printf '\e[31m%s\e[0m\n' "$*"; }

(( $# )) || { echo "$(t "Uso: $0 <carpeta o fichero>..." "Usage: $0 <folder or file>...")"; exit 2; }
for r in "$@"; do [[ -e $r ]] || { c_err "$(t "No existe: $r" "Does not exist: $r")"; exit 2; }; done

# Same patterns as the pre-push hook of install.sh (a test checks they match).
# Los mismos patrones que el hook pre-push de install.sh (un test lo comprueba).
PATRONES='-----BEGIN [A-Z ]*PRIVATE KEY-----|ghp_[A-Za-z0-9]{36}|github_pat_[A-Za-z0-9_]{20,}|sk-ant-[A-Za-z0-9_-]{20,}|AKIA[0-9A-Z]{16}|(password|passwd|pwd|secret|token|api[_-]?key)["'"'"']?[[:space:]]*[:=][[:space:]]*["'"'"']?[^[:space:]"'"'"']{6,}'
IPS='\b(192\.168|10\.[0-9]{1,3}|172\.(1[6-9]|2[0-9]|3[01]))\.[0-9]{1,3}\.[0-9]{1,3}\b'
CORREOS='[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}'
RUTAS='/home/[A-Za-z0-9._-]+|/Users/[A-Za-z0-9._-]+'

secretos=0
echo "$(t "Secretos:" "Secrets:")"
if command -v gitleaks >/dev/null; then
  for r in "$@"; do gitleaks dir --no-banner --redact "$r" || secretos=1; done
else
  if grep -rnEiI -- "$PATRONES" "$@"; then secretos=1; fi
fi
(( secretos )) && c_err "$(t "  Posibles secretos arriba: quitalos antes de compartir." "  Possible secrets above: remove them before sharing.")" \
               || c_ok "$(t "  No se han encontrado (no es una garantia)." "  None found (not a guarantee).")"

echo "$(t "Datos sensibles (revisalos: IPs internas, correos, rutas de usuario):" "Sensitive data (review them: internal IPs, e-mails, home paths):")"
sens="$(grep -rnoEI -e "$IPS" -e "$CORREOS" -e "$RUTAS" "$@" || true)"
if [[ -n $sens ]]; then c_warn "$sens"; else c_ok "$(t "  Ninguno." "  None.")"; fi
(( secretos == 0 ))
