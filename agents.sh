#!/usr/bin/env bash
# ia-cortex - Shared Markdown memory for AI coding agents
# Copyright (C) 2026 Xosé Brais Noya García (@xoseng)
# Licensed under the GNU General Public License v3.0 or later.
# See the LICENSE file or <https://www.gnu.org/licenses/>.
# =============================================================================
#  agents.sh
#  Turns the agents of the cortex (one neutral Markdown file each) into the
#  format of each AI, removes them, lists them and checks their YAML header.
#  Convierte los agentes del cortex (un fichero Markdown neutro cada uno) al
#  formato de cada IA, los quita, los lista y revisa su cabecera YAML.
#
#  Usage / uso:
#    agents.sh list  [--project DIR]
#    agents.sh check [FILE...]
#    agents.sh install NAME|FILE (--project DIR | --global) [--claude] [--opencode] [--dry-run] [--yes]
#    agents.sh rm      NAME      (--project DIR | --global) [--claude] [--opencode] [--dry-run] [--yes]
#
#  - Claude Code: <DIR>/.claude/agents/ or ~/.claude/agents/
#    OpenCode:    <DIR>/.opencode/agents/ or ~/.config/opencode/agents/
#  - Generated files carry a marker: a file without it (your own agent) is
#    never overwritten or removed. Before replacing or removing one, a copy
#    goes to backup-configs/.
#    Los ficheros generados llevan un marcador: uno sin él (un agente tuyo)
#    nunca se pisa ni se borra. Antes de sustituir o quitar uno, se copia en
#    backup-configs/.
#  - It never touches any setting of Claude or OpenCode: it only writes agent
#    files. It shows the plan and waits for your OK (--yes: OK already given).
#    Nunca toca ningún ajuste de Claude ni de OpenCode: solo escribe ficheros
#    de agente. Enseña el plan y espera tu OK (--yes: OK ya dado).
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
FECHA="$(date +%Y-%m-%d_%H%M%S)"
MARCA="<!-- ia-cortex:agent v$VERSION"
MARCA_RE='^<!-- ia-cortex:agent v'

c_ok()   { printf '\e[32m%s\e[0m\n' "$*"; }
c_info() { printf '\e[36m%s\e[0m\n' "$*"; }
c_warn() { printf '\e[33m%s\e[0m\n' "$*"; }
c_err()  { printf '\e[31m%s\e[0m\n' "$*" >&2; }
preguntar_sn() { local r; read -r -p "$1 $(t '[s/N]' '[y/N]') " r || true; [[ ${r:-N} =~ ^[sSyY]$ ]]; }
leer_conf() { [[ -f $CONF_FILE ]] && sed -n "s/^$1=//p" "$CONF_FILE" | tail -1 || true; }
CORTEX="$(leer_conf CORTEX_DIR)"

# --- YAML header of a neutral agent file / cabecera YAML de un agente neutro ------
# Allowed keys; every value in double quotes (a value with ": " and no quotes
# breaks strict YAML readers, as happened once).
# Claves permitidas; todo valor entre comillas dobles (un valor con ": " y sin
# comillas rompe a los lectores YAML estrictos, como ya pasó).
CLAVES="name description role base claude-model claude-effort claude-tools opencode-model opencode-edit opencode-shell opencode-shell-allow"

cabecera() {   # cabecera <file/fichero> -> lines between the first two "---" / líneas entre los dos primeros "---"
  awk 'NR==1 && $0!="---"{exit} NR==1{next} $0=="---"{exit} {print}' "$1"
}
cuerpo() {   # cuerpo <file/fichero> -> what follows the header / lo que va tras la cabecera
  awk 'NR==1 && $0=="---"{c=1; next} c && $0=="---"{c=0; s=1; next} s' "$1"
}
valor() {   # valor <key/clave> <header/cabecera> -> value without quotes / valor sin comillas
  sed -n "s/^$1:[[:space:]]*\"\\(.*\\)\"[[:space:]]*\$/\\1/p" <<<"$2" | head -1
}

# validar <file/fichero> -> prints one line per problem; returns the number of errors
# validar <fichero> -> una línea por problema; devuelve el número de errores
validar() {
  local f="$1" cab linea clave v n=0 nombre esperado
  if [[ "$(head -n1 "$f")" != "---" ]]; then
    echo "$(t "$f: la primera linea tiene que ser ---" "$f: the first line must be ---")"; return 1
  fi
  if [[ "$(awk 'NR>1 && $0=="---"{print "si"; exit}' "$f")" != si ]]; then
    echo "$(t "$f: la cabecera no se cierra con ---" "$f: the header is not closed with ---")"; return 1
  fi
  cab="$(cabecera "$f")"
  while IFS= read -r linea; do
    [[ -z ${linea//[[:space:]]/} || $linea == \#* ]] && continue
    if [[ ! $linea =~ ^([a-z-]+):[[:space:]]*(.*)$ ]]; then
      echo "$(t "$f: linea no valida en la cabecera: $linea" "$f: invalid header line: $linea")"; n=$((n+1)); continue
    fi
    clave="${BASH_REMATCH[1]}"; v="${BASH_REMATCH[2]}"
    [[ " $CLAVES " == *" $clave "* ]] || { echo "$(t "$f: clave desconocida: $clave" "$f: unknown key: $clave")"; n=$((n+1)); }
    if [[ ! $v =~ ^\"[^\"]*\"[[:space:]]*$ ]]; then
      echo "$(t "$f: el valor de $clave tiene que ir entre comillas dobles (y sin comillas dentro)" "$f: the value of $clave must be in double quotes (and contain no quotes)")"; n=$((n+1))
    fi
  done <<<"$cab"
  for clave in name description role; do
    [[ -n "$(valor "$clave" "$cab")" ]] || { echo "$(t "$f: falta $clave (obligatorio)" "$f: missing $clave (required)")"; n=$((n+1)); }
  done
  nombre="$(valor name "$cab")"; esperado="$(basename "$f" .md)"
  if [[ -n $nombre ]]; then
    [[ $nombre =~ ^[a-z0-9][a-z0-9-]*$ ]] || { echo "$(t "$f: name solo admite minusculas, numeros y guiones: $nombre" "$f: name only allows lowercase, digits and hyphens: $nombre")"; n=$((n+1)); }
    [[ $nombre == "$esperado" ]] || { echo "$(t "$f: name ($nombre) no coincide con el nombre del fichero ($esperado)" "$f: name ($nombre) does not match the file name ($esperado)")"; n=$((n+1)); }
  fi
  v="$(valor role "$cab")"
  [[ -z $v || $v == subagent || $v == primary ]] || { echo "$(t "$f: role tiene que ser subagent o primary: $v" "$f: role must be subagent or primary: $v")"; n=$((n+1)); }
  v="$(valor claude-model "$cab")"
  [[ -z $v || $v =~ ^(sonnet|opus|haiku|fable|inherit|claude-[a-z0-9.-]+)$ ]] || { echo "$(t "$f: claude-model no valido: $v (sonnet, opus, haiku, fable, inherit o un id claude-...)" "$f: invalid claude-model: $v (sonnet, opus, haiku, fable, inherit or a claude-... id)")"; n=$((n+1)); }
  v="$(valor claude-effort "$cab")"
  [[ -z $v || $v =~ ^(low|medium|high|xhigh|max)$ ]] || { echo "$(t "$f: claude-effort no valido: $v (low, medium, high, xhigh, max)" "$f: invalid claude-effort: $v (low, medium, high, xhigh, max)")"; n=$((n+1)); }
  v="$(valor opencode-model "$cab")"
  [[ -z $v || $v =~ ^[A-Za-z0-9._-]+/[A-Za-z0-9._:/-]+(#[A-Za-z0-9._-]+)?$ ]] || { echo "$(t "$f: opencode-model no valido: $v (proveedor/modelo o proveedor/modelo#variante)" "$f: invalid opencode-model: $v (provider/model or provider/model#variant)")"; n=$((n+1)); }
  for clave in opencode-edit opencode-shell; do
    v="$(valor "$clave" "$cab")"
    [[ -z $v || $v =~ ^(allow|ask|deny)$ ]] || { echo "$(t "$f: $clave tiene que ser allow, ask o deny: $v" "$f: $clave must be allow, ask or deny: $v")"; n=$((n+1)); }
  done
  [[ -n "$(cuerpo "$f" | tr -d '[:space:]')" ]] || { echo "$(t "$f: sin instrucciones debajo de la cabecera" "$f: no instructions below the header")"; n=$((n+1)); }
  return "$n"
}

# --- generated formats / formatos generados ---------------------------------------
# The marker goes right after the header: both AIs need "---" on line 1.
# El marcador va justo después de la cabecera: las dos IAs necesitan "---" en la línea 1.
marcador() { echo "$MARCA (generated from $1 by ia-cortex: edit that file and run agents.sh install again) -->"; }
cuerpo_sin_plantilla() { cuerpo "$1" | grep -v '^<!-- ia-cortex:agent-template v'; }

gen_claude() {   # gen_claude <source/origen> <shown name/nombre mostrado>
  local cab v; cab="$(cabecera "$1")"
  echo "---"
  echo "name: $(valor name "$cab")"
  echo "description: \"$(valor description "$cab")\""
  v="$(valor claude-tools "$cab")";  [[ -n $v ]] && echo "tools: $v"
  v="$(valor claude-model "$cab")";  [[ -n $v ]] && echo "model: $v"
  v="$(valor claude-effort "$cab")"; [[ -n $v ]] && echo "effort: $v"
  echo "---"
  marcador "$2"
  cuerpo_sin_plantilla "$1"
}

gen_opencode() {   # gen_opencode <source/origen> <shown name/nombre mostrado>
  # OpenCode V2 format: "permissions" is an ordered list, the last matching rule wins.
  # Formato V2 de OpenCode: "permissions" es una lista ordenada, gana la última regla que encaje.
  local cab v edit shell lista p modo
  cab="$(cabecera "$1")"
  modo="subagent"; [[ "$(valor role "$cab")" == primary ]] && modo="primary"
  echo "---"
  echo "description: \"$(valor description "$cab")\""
  echo "mode: $modo"
  v="$(valor opencode-model "$cab")"; [[ -n $v ]] && echo "model: \"$v\""
  edit="$(valor opencode-edit "$cab")"; shell="$(valor opencode-shell "$cab")"; lista="$(valor opencode-shell-allow "$cab")"
  if [[ -n $edit || -n $shell ]]; then
    echo "permissions:"
    [[ -n $edit ]]  && printf '  - action: edit\n    resource: "*"\n    effect: %s\n' "$edit"
    if [[ -n $shell ]]; then
      printf '  - action: shell\n    resource: "*"\n    effect: %s\n' "$shell"
      if [[ $shell != allow && -n $lista ]]; then
        while IFS= read -r p; do
          p="$(sed 's/^[[:space:]]*//; s/[[:space:]]*$//' <<<"$p")"; [[ -z $p ]] && continue
          printf '  - action: shell\n    resource: "%s"\n    effect: allow\n' "$p"
        done < <(tr ',' '\n' <<<"$lista")
      fi
    fi
  fi
  echo "---"
  marcador "$2"
  cuerpo_sin_plantilla "$1"
}

# --- targets / destinos -------------------------------------------------------------
hay_claude()   { command -v claude   >/dev/null || [[ -d $HOME/.claude ]]; }
hay_opencode() { command -v opencode >/dev/null || [[ -d $HOME/.config/opencode ]]; }

# destino <ai/ia> -> folder where its agents go / carpeta donde van sus agentes
destino() {
  if [[ -n $PROYECTO ]]; then
    [[ $1 == claude ]] && echo "$PROYECTO/.claude/agents" || echo "$PROYECTO/.opencode/agents"
  else
    [[ $1 == claude ]] && echo "$HOME/.claude/agents" || echo "$HOME/.config/opencode/agents"
  fi
}

# copia previa de un fichero generado en backup-configs/<ia>/<fecha>/agents/
copia_previa() {   # copia_previa <ai/ia> <file/fichero>
  local bk
  if [[ -n $CORTEX && -d $CORTEX ]]; then bk="$CORTEX/backup-configs/$1/$FECHA/agents"
  else bk="$HOME/.local/share/ia-cortex-backups/$1/$FECHA/agents"; fi
  mkdir -p "$bk"; cp -a "$2" "$bk/"
}

# buscar_origen <name or file> -> neutral source file (catalog first, then the base templates)
# buscar_origen <nombre o fichero> -> fichero neutro de origen (antes el catálogo, luego las plantillas base)
buscar_origen() {
  local n="$1" c
  if [[ $n == */* || $n == *.md ]]; then [[ -f $n ]] && { realpath "$n"; return 0; }; return 1; fi
  for c in "${CORTEX:+$CORTEX/agents/$n.md}" "${CORTEX:+$CORTEX/scripts/agent-templates/$n.md}" "$SCRIPT_DIR/agent-templates/$n.md"; do
    [[ -n $c && -f $c ]] && { echo "$c"; return 0; }
  done
  return 1
}

# --- arguments / argumentos -----------------------------------------------------------
ORDEN="${1:-}"; [[ $# -gt 0 ]] && shift
PROYECTO=""; GLOBAL=no; SOLO_CLAUDE=no; SOLO_OC=no; DRY=no; SI=no; ARGS=()
while (( $# )); do
  case "$1" in
    --project) PROYECTO="${2:-}"; shift 2 || { c_err "$(t "Falta la carpeta tras --project" "Missing folder after --project")"; exit 1; } ;;
    --global)  GLOBAL=si; shift ;;
    --claude)  SOLO_CLAUDE=si; shift ;;
    --opencode) SOLO_OC=si; shift ;;
    --dry-run) DRY=si; shift ;;
    --yes|-y)  SI=si; shift ;;
    *) ARGS+=("$1"); shift ;;
  esac
done
if [[ -n $PROYECTO ]]; then
  [[ -d $PROYECTO ]] || { c_err "$(t "No existe la carpeta del proyecto: $PROYECTO" "Project folder does not exist: $PROYECTO")"; exit 1; }
  PROYECTO="$(realpath "$PROYECTO")"
fi
IAS=()
if [[ $SOLO_CLAUDE == si || $SOLO_OC == si ]]; then
  [[ $SOLO_CLAUDE == si ]] && IAS+=(claude); [[ $SOLO_OC == si ]] && IAS+=(opencode)
else
  hay_claude && IAS+=(claude); hay_opencode && IAS+=(opencode)
fi

ambito() {   # --project or --global is required: never guessed / se exige --project o --global: nunca se adivina
  if [[ -n $PROYECTO && $GLOBAL == si ]] || [[ -z $PROYECTO && $GLOBAL == no ]]; then
    c_err "$(t "Indica donde: --project <carpeta> (recomendado: solo ese proyecto) o --global (todas las sesiones; Claude carga la descripcion de cada agente global en cada sesion)." "Say where: --project <folder> (recommended: that project only) or --global (every session; Claude loads the description of each global agent in every session).")"
    exit 1
  fi
  (( ${#IAS[@]} )) || { c_err "$(t "No se detecta Claude Code ni OpenCode." "Neither Claude Code nor OpenCode detected.")"; exit 1; }
}
confirmar() {
  [[ $DRY == si ]] && { c_info "$(t "--dry-run: este es el plan. No se ha cambiado nada." "--dry-run: this is the plan. Nothing was changed.")"; exit 0; }
  [[ $SI == si ]] && return 0
  preguntar_sn "$(t "Seguir?" "Continue?")" || { c_warn "$(t "Cancelado. No se ha cambiado nada." "Cancelled. Nothing was changed.")"; exit 0; }
}

case "$ORDEN" in
  # ---------------------------------------------------------------------------------
  check|revisar)
    FICHEROS=("${ARGS[@]}")
    if (( ${#FICHEROS[@]} == 0 )); then
      for d in "${CORTEX:+$CORTEX/agents}" "$SCRIPT_DIR/agent-templates"; do
        [[ -n $d && -d $d ]] && while IFS= read -r f; do FICHEROS+=("$f"); done \
          < <(find "$d" -maxdepth 1 -type f -name '*.md' ! -name INDEX.md | sort)
      done
    fi
    errores=0
    for f in "${FICHEROS[@]}"; do
      if salida="$(validar "$f")"; then c_ok "✓ $f"
      else errores=$((errores+1)); c_err "✗ $f"; sed 's/^/    /' <<<"$salida" >&2; fi
    done
    (( ${#FICHEROS[@]} )) || c_info "$(t "No hay agentes que revisar." "No agents to check.")"
    (( errores == 0 )) ;;

  # ---------------------------------------------------------------------------------
  list|lista)
    c_info "$(t "Catalogo (agents/ del cortex):" "Catalog (cortex agents/):")"
    hay=0
    if [[ -n $CORTEX && -d $CORTEX/agents ]]; then
      while IFS= read -r f; do
        cab="$(cabecera "$f")"; hay=1
        printf '  %-20s %-9s %s\n' "$(basename "$f" .md)" "$(valor role "$cab")" "$(valor description "$cab")"
      done < <(find "$CORTEX/agents" -maxdepth 1 -type f -name '*.md' ! -name INDEX.md | sort)
    fi
    (( hay )) || echo "$(t "  (vacio)" "  (empty)")"
    c_info "$(t "Plantillas base (scripts/agent-templates/):" "Base templates (scripts/agent-templates/):")"
    dir_pl="$SCRIPT_DIR/agent-templates"; [[ -d $dir_pl ]] || dir_pl="${CORTEX:-}/scripts/agent-templates"
    [[ -d $dir_pl ]] && while IFS= read -r f; do
      printf '  %-20s %s\n' "$(basename "$f" .md)" "$(valor role "$(cabecera "$f")")"
    done < <(find "$dir_pl" -maxdepth 1 -type f -name '*.md' | sort)
    c_info "$(t "Instalados (generados por ia-cortex):" "Installed (generated by ia-cortex):")"
    hay=0
    for par in "claude:$HOME/.claude/agents" "opencode:$HOME/.config/opencode/agents" \
               ${PROYECTO:+"claude:$PROYECTO/.claude/agents"} ${PROYECTO:+"opencode:$PROYECTO/.opencode/agents"}; do
      d="${par#*:}"; [[ -d $d ]] || continue
      while IFS= read -r f; do
        grep -q "$MARCA_RE" "$f" || continue
        hay=1; echo "  ${par%%:*}: $f"
      done < <(find "$d" -maxdepth 1 -type f -name '*.md' | sort)
    done
    (( hay )) || echo "$(t "  (ninguno)" "  (none)")" ;;

  # ---------------------------------------------------------------------------------
  install|instalar)
    (( ${#ARGS[@]} == 1 )) || { c_err "$(t "Uso: agents.sh install NOMBRE|FICHERO (--project DIR | --global)" "Usage: agents.sh install NAME|FILE (--project DIR | --global)")"; exit 1; }
    ambito
    ORIGEN="$(buscar_origen "${ARGS[0]}")" || { c_err "$(t "No encuentro el agente ${ARGS[0]} (ni en agents/ ni en las plantillas)" "Agent ${ARGS[0]} not found (neither in agents/ nor in the templates)")"; exit 1; }
    if ! salida="$(validar "$ORIGEN")"; then
      c_err "$(t "La cabecera de $ORIGEN tiene errores; no se instala:" "The header of $ORIGEN has errors; not installed:")"; sed 's/^/    /' <<<"$salida" >&2; exit 1
    fi
    NOMBRE="$(valor name "$(cabecera "$ORIGEN")")"; ROL="$(valor role "$(cabecera "$ORIGEN")")"
    MOSTRADO="${ORIGEN#"${CORTEX:-/nonexistent}"/}"
    c_info "$(t "PLAN: instalar el agente $NOMBRE (desde $MOSTRADO)" "PLAN: install the agent $NOMBRE (from $MOSTRADO)")"
    declare -A ACCION=()
    for ia in "${IAS[@]}"; do
      dst="$(destino "$ia")/$NOMBRE.md"
      if [[ $ia == claude && $ROL == primary ]]; then
        ACCION[$ia]=saltar
        echo "$(t "  claude  : no se genera. En Claude el orquestador es la sesion principal: el INDEX.md del proyecto le dice que siga $MOSTRADO" "  claude  : not generated. In Claude the orchestrator is the main session: the project INDEX.md tells it to follow $MOSTRADO")"
      elif [[ -f $dst ]] && ! grep -q "$MARCA_RE" "$dst"; then
        ACCION[$ia]=saltar
        c_warn "$(t "  $ia: ya existe $dst y no es de ia-cortex: no se toca" "  $ia: $dst already exists and is not from ia-cortex: left untouched")"
      elif [[ -f $dst ]]; then
        ACCION[$ia]=actualizar; echo "$(t "  $ia: actualizar $dst (copia previa en backup-configs/)" "  $ia: update $dst (backup first in backup-configs/)")"
      else
        ACCION[$ia]=crear; echo "$(t "  $ia: crear $dst" "  $ia: create $dst")"
      fi
    done
    [[ " ${ACCION[*]} " == *" crear "* || " ${ACCION[*]} " == *" actualizar "* ]] || { c_info "$(t "Nada que hacer." "Nothing to do.")"; exit 0; }
    confirmar
    for ia in "${IAS[@]}"; do
      [[ ${ACCION[$ia]} == saltar ]] && continue
      dir="$(destino "$ia")"; dst="$dir/$NOMBRE.md"; tmp="$(mktemp)"
      if [[ $ia == claude ]]; then gen_claude "$ORIGEN" "$MOSTRADO" > "$tmp"; else gen_opencode "$ORIGEN" "$MOSTRADO" > "$tmp"; fi
      if [[ -f $dst ]] && cmp -s "$tmp" "$dst"; then
        c_info "$(t "  $ia: $dst ya esta al dia" "  $ia: $dst already up to date")"; rm -f "$tmp"; continue
      fi
      [[ -f $dst ]] && copia_previa "$ia" "$dst"
      mkdir -p "$dir"; cat "$tmp" > "$dst"; rm -f "$tmp"
      c_ok "$(t "  $ia: $dst listo" "  $ia: $dst ready")"
    done ;;

  # ---------------------------------------------------------------------------------
  rm|quitar|borrar)
    (( ${#ARGS[@]} == 1 )) || { c_err "$(t "Uso: agents.sh rm NOMBRE (--project DIR | --global)" "Usage: agents.sh rm NAME (--project DIR | --global)")"; exit 1; }
    ambito
    NOMBRE="${ARGS[0]}"; QUITAR=()
    c_info "$(t "PLAN: quitar el agente generado $NOMBRE (el de agents/ del cortex no se toca)" "PLAN: remove the generated agent $NOMBRE (the one in the cortex agents/ is not touched)")"
    for ia in "${IAS[@]}"; do
      dst="$(destino "$ia")/$NOMBRE.md"
      if [[ ! -f $dst ]]; then echo "$(t "  $ia: no hay $dst" "  $ia: no $dst")"
      elif ! grep -q "$MARCA_RE" "$dst"; then c_warn "$(t "  $ia: $dst no es de ia-cortex: no se toca" "  $ia: $dst is not from ia-cortex: left untouched")"
      else QUITAR+=("$ia:$dst"); echo "$(t "  $ia: quitar $dst (copia previa en backup-configs/)" "  $ia: remove $dst (backup first in backup-configs/)")"; fi
    done
    (( ${#QUITAR[@]} )) || { c_info "$(t "Nada que hacer." "Nothing to do.")"; exit 0; }
    confirmar
    for q in "${QUITAR[@]}"; do
      copia_previa "${q%%:*}" "${q#*:}"; rm -f -- "${q#*:}"
      c_ok "$(t "  quitado ${q#*:}" "  removed ${q#*:}")"
    done ;;

  # ---------------------------------------------------------------------------------
  ""|-h|--help|help|ayuda)
    sed -n '/^#  Usage/,/^#  - Claude/p' "${BASH_SOURCE[0]}" | sed '$d; s/^#//' ;;
  *)
    c_err "$(t "Orden desconocida: $ORDEN (list, check, install, rm)" "Unknown command: $ORDEN (list, check, install, rm)")"; exit 1 ;;
esac
