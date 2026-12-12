#!/usr/bin/env bash
# ia-cortex - Shared Markdown memory for AI coding agents
# Copyright (C) 2026 Xosé Brais Noya García (@xoseng)
# Licensed under the GNU General Public License v3.0 or later.
# See the LICENSE file or <https://www.gnu.org/licenses/>.
# =============================================================================
#  sync.sh
#  Syncs the cortex with its remote repo (GitHub): pulls what other machines
#  changed and pushes yours.
#  Sincroniza el cortex con su repo remoto (GitHub): baja lo de otros equipos
#  y sube lo tuyo.
#
#  - If there are uncommitted changes, it shows them and asks for OK before the commit.
#    Si hay cambios sin commit, los enseña y pide OK antes del commit.
#  - Pulls with "git pull --rebase" and pushes with "git push" (the hook checks secrets).
#    Baja con "git pull --rebase" y sube con "git push" (el hook revisa secretos).
#  - If there are conflicts it STOPS: it never resolves anything on its own.
#    Si hay conflictos SE PARA: no resuelve nada por su cuenta.
#  - Usage / uso: ./sync.sh [cortex-path / ruta-del-cortex]
#  - Tip: run it when you start and when you finish working on each machine.
#    Consejo: hazlo al empezar y al terminar de trabajar en cada equipo.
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
CONF_FILE="$HOME/.config/ia-cortex/config"
FECHA="$(date +%Y-%m-%d_%H%M%S)"

c_ok()   { printf '\e[32m%s\e[0m\n' "$*"; }
c_info() { printf '\e[36m%s\e[0m\n' "$*"; }
c_warn() { printf '\e[33m%s\e[0m\n' "$*"; }
c_err()  { printf '\e[31m%s\e[0m\n' "$*" >&2; }
preguntar_sn() { local r; read -r -p "$1 $(t '[s/N]' '[y/N]') " r || true; [[ ${r:-N} =~ ^[sSyY]$ ]]; }

# --- path and prior checks / ruta y comprobaciones previas ------------------------
CORTEX="${1:-}"
if [[ -z $CORTEX && -f $CONF_FILE ]]; then
  CORTEX="$( { sed -n 's/^CORTEX_DIR=//p' "$CONF_FILE" || true; } | tail -1)"
fi
CORTEX="${CORTEX%/}"
[[ -n $CORTEX ]]   || { c_err "$(t "No se sabe la ruta del cortex (no hay $CONF_FILE). Pasala: $0 <ruta>" "Cortex path unknown (no $CONF_FILE). Pass it: $0 <path>")"; exit 1; }
[[ -d $CORTEX ]]   || { c_err "$(t "No existe $CORTEX" "$CORTEX does not exist")"; exit 1; }
command -v git >/dev/null || { c_err "$(t "git no esta instalado." "git is not installed.")"; exit 1; }
[[ -d $CORTEX/.git ]] || { c_err "$(t "El cortex no usa git: no hay nada que sincronizar." "The cortex does not use git: nothing to sync.")"; exit 1; }
g() { git -C "$CORTEX" "$@"; }
g remote get-url origin >/dev/null 2>&1 || { c_err "$(t "El cortex no tiene remoto (origin). Crealo con el instalador." "The cortex has no remote (origin). Create it with the installer.")"; exit 1; }
# conflicts left over from a previous sync
# conflictos pendientes de un sync anterior
if [[ -d $CORTEX/.git/rebase-merge || -d $CORTEX/.git/rebase-apply ]]; then
  c_err "$(t "Hay una sincronizacion a medias con conflictos sin resolver:" "A sync was left half-done with unresolved conflicts:")"
  g diff --name-only --diff-filter=U | sed 's/^/    /'
  echo
  echo "$(t "  Opcion A, resolver: edita esos ficheros (quita las marcas <<<<<<< ======= >>>>>>>)," "  Option A, resolve: edit those files (remove the <<<<<<< ======= >>>>>>> markers),")"
  echo "$(t "           luego:  git -C \"$CORTEX\" add <fichero>  y  git -C \"$CORTEX\" rebase --continue" "           then:  git -C \"$CORTEX\" add <file>  and  git -C \"$CORTEX\" rebase --continue")"
  echo "$(t "  Opcion B, deshacer: git -C \"$CORTEX\" rebase --abort   (todo queda como antes del sync)" "  Option B, undo: git -C \"$CORTEX\" rebase --abort   (everything back to before the sync)")"
  echo "$(t "  Despues vuelve a ejecutar este script." "  Then run this script again.")"
  exit 1
fi

RAMA="$(g symbolic-ref --short HEAD 2>/dev/null || true)"
[[ -n $RAMA ]] || { c_err "$(t "No estas en ninguna rama (HEAD suelto). Revisalo con: git -C \"$CORTEX\" status" "You are not on any branch (detached HEAD). Check with: git -C \"$CORTEX\" status")"; exit 1; }

if ! g rev-parse -q --verify HEAD >/dev/null; then
  c_err "$(t "La rama $RAMA no tiene ningun commit. Si acabas de clonar, comprueba la rama por defecto del remoto:" "Branch $RAMA has no commits. If you just cloned, check the remote's default branch:")"
  echo "    git -C \"$CORTEX\" fetch origin && git -C \"$CORTEX\" checkout main"
  exit 1
fi

c_info "$(t "Sincronizando $CORTEX ($RAMA) con $(g remote get-url origin)" "Syncing $CORTEX ($RAMA) with $(g remote get-url origin)")"

# --- 1. uncommitted changes / cambios sin commit ----------------------------------
if [[ -n "$(g status --porcelain)" ]]; then
  echo
  c_info "$(t "Hay cambios sin commit:" "There are uncommitted changes:")"
  g -c color.status=never status --short | head -n 30 | sed 's/^/    /'
  if preguntar_sn "$(t "Hacer commit con estos cambios antes de sincronizar?" "Commit these changes before syncing?")"; then
    g add -A && g commit -q -m "ia-cortex: sync $FECHA" && c_ok "$(t "Commit hecho" "Commit done")"
  else
    c_warn "$(t "Sin commit no se puede sincronizar. No se ha cambiado nada." "Cannot sync without a commit. Nothing was changed.")"
    exit 1
  fi
fi

# --- 2. pull / bajar --------------------------------------------------------------
if ! g fetch -q origin; then
  c_err "$(t "No se puede conectar con el remoto (¿sin red o sin permisos?). No se ha cambiado nada." "Cannot reach the remote (no network or no permission?). Nothing was changed.")"
  exit 1
fi
BAJADOS=0
if g rev-parse -q --verify "refs/remotes/origin/$RAMA" >/dev/null; then
  BAJADOS=$(g rev-list --count "HEAD..origin/$RAMA")
  if (( BAJADOS > 0 )); then
    if ! g -c rebase.autoStash=false rebase -q "origin/$RAMA" >/dev/null 2>&1; then
      echo
      c_err "$(t "CONFLICTO: los mismos ficheros han cambiado aqui y en otro equipo:" "CONFLICT: the same files changed here and on another machine:")"
      g diff --name-only --diff-filter=U | sed 's/^/    /'
      echo
      echo "$(t "  No se ha subido nada. Tienes dos opciones:" "  Nothing was pushed. You have two options:")"
      echo "$(t "  A) Resolverlo: pide a la IA \"/ia-cortex sync\" para que te ayude, o edita los" "  A) Resolve it: ask the AI \"/ia-cortex sync\" for help, or edit the")"
      echo "$(t "     ficheros (quita las marcas <<<<<<< ======= >>>>>>>) y luego:" "     files (remove the <<<<<<< ======= >>>>>>> markers) and then:")"
      echo "$(t "       git -C \"$CORTEX\" add <fichero>  y  git -C \"$CORTEX\" rebase --continue" "       git -C \"$CORTEX\" add <file>  and  git -C \"$CORTEX\" rebase --continue")"
      echo "$(t "  B) Deshacer: git -C \"$CORTEX\" rebase --abort   (todo queda como antes del sync)" "  B) Undo: git -C \"$CORTEX\" rebase --abort   (everything back to before the sync)")"
      echo "$(t "  Despues vuelve a ejecutar este script." "  Then run this script again.")"
      exit 1
    fi
    c_ok "$(t "Bajados $BAJADOS commit(s) de otro equipo" "Pulled $BAJADOS commit(s) from another machine")"
  fi
else
  c_info "$(t "El remoto aun no tiene la rama $RAMA: solo se subira" "The remote does not have branch $RAMA yet: push only")"
fi

# --- 3. push / subir --------------------------------------------------------------
if g rev-parse -q --verify "refs/remotes/origin/$RAMA" >/dev/null; then
  SUBIR=$(g rev-list --count "origin/$RAMA..HEAD")
else
  SUBIR=$(g rev-list --count HEAD)
fi
if (( SUBIR > 0 )); then
  if g push -q -u origin "$RAMA"; then
    c_ok "$(t "Subidos $SUBIR commit(s)" "Pushed $SUBIR commit(s)")"
  else
    c_err "$(t "No se ha podido subir (mira el mensaje de arriba: puede ser el hook de secretos)." "Could not push (see the message above: it may be the secrets hook).")"
    exit 1
  fi
fi

(( BAJADOS == 0 && SUBIR == 0 )) && c_ok "$(t "Ya estaba todo sincronizado" "Everything was already in sync")"
c_ok "$(t "Sincronizado." "In sync.")"
