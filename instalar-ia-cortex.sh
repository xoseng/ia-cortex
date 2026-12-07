#!/usr/bin/env bash
# =============================================================================
#  instalar-ia-cortex.sh
#  Crea (o actualiza) ia-cortex: una memoria compartida en Markdown para
#  Claude Code y OpenCode, con copias de la configuracion de cada IA.
#
#  - Se puede ejecutar varias veces: no pisa notas existentes y actualiza
#    las referencias si cambias la ruta.
#  - No usa sudo y solo toca ficheros de tu usuario.
#  - Antes de cambiar nada te ensena el plan y espera tu OK.
# =============================================================================
set -euo pipefail

RUTA_DEFECTO="/mnt/work/ia-cortex"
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

# --- utilidades ---------------------------------------------------------------
c_ok()   { printf '\e[32m%s\e[0m\n' "$*"; }
c_info() { printf '\e[36m%s\e[0m\n' "$*"; }
c_warn() { printf '\e[33m%s\e[0m\n' "$*"; }
c_err()  { printf '\e[31m%s\e[0m\n' "$*" >&2; }

preguntar_sn() {   # preguntar_sn "texto" [S|N]  -> 0 = si
  local def="${2:-N}" r
  local op="[s/N]"; [[ $def == S ]] && op="[S/n]"
  read -r -p "$1 $op " r || true
  r="${r:-$def}"
  [[ $r =~ ^[sSyY]$ ]]
}

# --- 0. aviso inicial -------------------------------------------------------------
cat <<'EOF'
==============================================================================
 ia-cortex: memoria compartida para tus IAs (Claude Code, OpenCode)
==============================================================================
 Las NORMAS GENERALES (las que valen para todos los proyectos) van en:
     ~/.claude/CLAUDE.md
 Ejemplo de normas que puedes poner ahi:
     ## Normas
     - Antes de responder, revisar que no hay conflicto con estas normas.
     - Si hay dudas, preguntar. No dar nada por sentado; si se supone algo, avisar.
     - Antes de modificar cualquier cosa, ensenar que se va a hacer y esperar mi OK.

 Lo que la IA APRENDE (equipo, red, errores resueltos...) va en ia-cortex.
==============================================================================
EOF

# --- 1. ruta ----------------------------------------------------------------------
RUTA_ANTERIOR=""
[[ -f $CONF_FILE ]] && RUTA_ANTERIOR="$(sed -n 's/^CORTEX_DIR=//p' "$CONF_FILE")"
DEF="${RUTA_ANTERIOR:-$RUTA_DEFECTO}"
read -r -p "Ruta de ia-cortex [$DEF]: " CORTEX || true
CORTEX="${CORTEX:-$DEF}"
CORTEX="${CORTEX/#\~/$HOME}"
CORTEX="${CORTEX%/}"
[[ $CORTEX == /* ]] || { c_err "La ruta tiene que ser absoluta."; exit 1; }

# --- 2. deteccion -----------------------------------------------------------------
HAY_CLAUDE=no;   { command -v claude   >/dev/null || [[ -d $CLAUDE_DIR   ]]; } && HAY_CLAUDE=si
HAY_OPENCODE=no; { command -v opencode >/dev/null || [[ -d $OPENCODE_DIR ]]; } && HAY_OPENCODE=si
HAY_JQ=no;       command -v jq >/dev/null && HAY_JQ=si

# --- 3. plan ----------------------------------------------------------------------
echo
c_info "PLAN"
echo "  Ruta del cortex : $CORTEX $( [[ -d $CORTEX ]] && echo '(ya existe: no se pisan notas)' )"
[[ -n $RUTA_ANTERIOR && $RUTA_ANTERIOR != "$CORTEX" ]] && \
  c_warn "  Ruta anterior   : $RUTA_ANTERIOR (se actualizan las referencias; la carpeta vieja NO se mueve ni se borra)"
echo "  Claude Code     : $HAY_CLAUDE"
echo "  OpenCode        : $HAY_OPENCODE"
echo
echo "  1. Crear (si faltan) INSTRUCCIONES.md, INDICE.md, README.md, temas/, backup-configs/"
echo "  2. Copiar configuracion actual a backup-configs/<ia>/$FECHA/ (nunca credenciales ni conversaciones)"
[[ $HAY_CLAUDE == si ]] && \
echo "  3. Claude: anadir/actualizar en $CLAUDE_MD un bloque entre marcadores que importa el cortex"
if [[ $HAY_OPENCODE == si ]]; then
  if [[ -f $OPENCODE_JSONC ]]; then
    echo "  4. OpenCode: tienes opencode.jsonc (con comentarios); te dire que lineas anadir a mano"
  elif [[ $HAY_JQ == no ]]; then
    echo "  4. OpenCode: falta 'jq'; te dire que anadir a mano (o instala jq y repite)"
  else
    echo "  4. OpenCode: anadir el cortex a \"instructions\" en $OPENCODE_JSON"
  fi
fi
echo "  5. Copiar instalar/desinstalar-ia-cortex.sh a $CORTEX/scripts/"
echo "  6. Preguntar si quieres git y, opcionalmente, subirlo a GitHub (repo privado)"
echo
preguntar_sn "Seguir?" N || { c_warn "Cancelado. No se ha cambiado nada."; exit 0; }

# --- 4. estructura ----------------------------------------------------------------
mkdir -p "$CORTEX/temas" "$CORTEX/backup-configs" "$CORTEX/scripts"
touch "$CORTEX/temas/.gitkeep"

# copia de los scripts (desde la carpeta donde esta este instalador)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ $SCRIPT_DIR != "$CORTEX/scripts" ]]; then
  for s in instalar-ia-cortex.sh desinstalar-ia-cortex.sh; do
    if [[ -f $SCRIPT_DIR/$s ]]; then
      cp -f "$SCRIPT_DIR/$s" "$CORTEX/scripts/$s"
      chmod +x "$CORTEX/scripts/$s"
      c_ok "Copiado scripts/$s"
    else
      c_warn "No encuentro $s junto al instalador (no se copia)"
    fi
  done
fi

if [[ ! -f $CORTEX/INSTRUCCIONES.md ]]; then
cat > "$CORTEX/INSTRUCCIONES.md" <<EOF
# ia-cortex: instrucciones para cualquier IA

Ruta del cortex: $CORTEX

## Leer
- INDICE.md tiene una linea por tema. Consultalo antes de preguntarme algo
  que podria estar ya apuntado.
- Abre un fichero de temas/ solo si la tarea lo necesita. No leas todo por si acaso.
- El cortex es la fuente de verdad. Tu memoria propia (la de Claude, la de
  OpenCode...) solo para cosas de esta sesion o de este proyecto. Si algo de
  tu memoria propia sirve en general, proponme pasarlo al cortex.
- Si no encuentras algo en el cortex, puedes usar tu memoria propia, pero dime
  de donde sale el dato.

## Guardar
- Al terminar una tarea en la que se aprendio algo duradero, proponme la nota:
  que fichero, y el texto exacto. Espera mi OK antes de escribir.
- Actualiza la nota existente en vez de crear otra o duplicar informacion.
- Cada tema nuevo lleva una linea en INDICE.md. INDICE.md no pasa de 40 lineas.
- Notas cortas y concretas. Nada de copiar conversaciones ni salidas largas.
- NUNCA guardes contrasenas, tokens, claves ni el contenido de ficheros de
  credenciales.

## Copias de configuracion
- Antes de modificar cualquier fichero de configuracion, copialo a
  backup-configs/<programa>/<AAAA-MM-DD_HHMMSS>/ manteniendo su ruta original
  (ej. backup-configs/sistema/2026-12-07_093000/etc/fstab).
- Si el fichero es de root, avisame: hara falta sudo para copiarlo.
- Nunca copies ficheros de credenciales (ej. /etc/samba/credentials/,
  ~/.claude/.credentials.json, ~/.claude.json, ~/.ssh/).

## Git
- Si el cortex es un repo git, despues de cambiarlo proponme el commit con un
  mensaje corto. No hagas push sin mi OK.
EOF
  c_ok "Creado INSTRUCCIONES.md"
else
  # solo actualiza la linea de la ruta
  sed -i "s|^Ruta del cortex: .*|Ruta del cortex: $CORTEX|" "$CORTEX/INSTRUCCIONES.md"
  c_info "INSTRUCCIONES.md ya existia (solo se ha actualizado la ruta)"
fi

if [[ ! -f $CORTEX/INDICE.md ]]; then
cat > "$CORTEX/INDICE.md" <<'EOF'
# Indice de ia-cortex
<!-- Una linea por tema: - [tema](temas/fichero.md): que contiene -->
EOF
  c_ok "Creado INDICE.md"
fi

if [[ ! -f $CORTEX/README.md ]]; then
cat > "$CORTEX/README.md" <<'EOF'
# ia-cortex

Memoria compartida en Markdown para Claude Code y OpenCode.

- INSTRUCCIONES.md: normas de uso para cualquier IA.
- INDICE.md: indice corto que se carga siempre.
- temas/: notas detalladas, se leen solo cuando hacen falta.
- backup-configs/: copias fechadas de configuracion antes de cada cambio.
- scripts/: instalar-ia-cortex.sh y desinstalar-ia-cortex.sh.

Reinstalar o cambiar de ruta: volver a ejecutar instalar-ia-cortex.sh.
(Documentacion completa: pendiente.)
EOF
  c_ok "Creado README.md"
fi

if [[ ! -f $CORTEX/.gitignore ]]; then
cat > "$CORTEX/.gitignore" <<'EOF'
# Por si acaso: nunca subir credenciales
.credentials.json
.claude.json
auth.json
*.key
*.pem
.env
EOF
fi

# --- 5. backups -------------------------------------------------------------------
copiar() {  # copiar <origen> <destino_dir>
  [[ -e $1 ]] || return 0
  mkdir -p "$2"
  cp -a "$1" "$2/"
  echo "    $(basename "$1")"
}

if [[ $HAY_CLAUDE == si ]]; then
  D="$CORTEX/backup-configs/claude/$FECHA"
  c_info "Copia de Claude en $D"
  for f in CLAUDE.md settings.json skills agents commands rules output-styles; do
    copiar "$CLAUDE_DIR/$f" "$D"
  done
fi
if [[ $HAY_OPENCODE == si ]]; then
  D="$CORTEX/backup-configs/opencode/$FECHA"
  c_info "Copia de OpenCode en $D"
  for f in opencode.json opencode.jsonc AGENTS.md agent agents command commands; do
    copiar "$OPENCODE_DIR/$f" "$D"
  done
fi

# --- 6. Claude: bloque con @imports -----------------------------------------------
if [[ $HAY_CLAUDE == si ]]; then
  mkdir -p "$CLAUDE_DIR"
  touch "$CLAUDE_MD"
  BLOQUE="$MARCA_INI
## Memoria compartida (ia-cortex)
@$CORTEX/INSTRUCCIONES.md
@$CORTEX/INDICE.md
$MARCA_FIN"
  if grep -qF "$MARCA_INI" "$CLAUDE_MD"; then
    # sustituir el bloque existente
    TMP="$(mktemp)"
    awk -v ini="$MARCA_INI" -v fin="$MARCA_FIN" -v bloque="$BLOQUE" '
      $0==ini {print bloque; salto=1; next}
      $0==fin {salto=0; next}
      !salto {print}' "$CLAUDE_MD" > "$TMP"
    cat "$TMP" > "$CLAUDE_MD"; rm -f "$TMP"
    c_ok "Claude: bloque ia-cortex actualizado en CLAUDE.md"
  else
    printf '\n%s\n' "$BLOQUE" >> "$CLAUDE_MD"
    c_ok "Claude: bloque ia-cortex anadido al final de CLAUDE.md"
  fi

  # norma antigua de .bak (ahora las copias van al cortex)
  if grep -n '\.bak' "$CLAUDE_MD" | grep -v 'ia-cortex' >/dev/null; then
    echo
    c_warn "En CLAUDE.md hay una norma con .bak (ahora las copias van al cortex):"
    grep -n '\.bak' "$CLAUDE_MD"
    if preguntar_sn "Borrar esa(s) linea(s)? (la copia ya esta en backup-configs)" N; then
      sed -i '/\.bak/d' "$CLAUDE_MD"
      c_ok "Linea(s) con .bak eliminada(s)"
    fi
  fi
fi

# --- 7. OpenCode: "instructions" ----------------------------------------------------
if [[ $HAY_OPENCODE == si ]]; then
  NUEVAS=("$CORTEX/INSTRUCCIONES.md" "$CORTEX/INDICE.md")
  if [[ -f $OPENCODE_JSONC || $HAY_JQ == no ]]; then
    echo
    c_warn "OpenCode: anade esto a \"instructions\" en tu fichero de configuracion:"
    printf '    "%s",\n    "%s"\n' "${NUEVAS[@]}"
  else
    mkdir -p "$OPENCODE_DIR"
    [[ -f $OPENCODE_JSON ]] || echo '{"$schema":"https://opencode.ai/config.json"}' > "$OPENCODE_JSON"
    TMP="$(mktemp)"
    jq --arg viejo "${RUTA_ANTERIOR:-__ninguna__}" \
       --arg a "${NUEVAS[0]}" --arg b "${NUEVAS[1]}" '
      .instructions = (
        ((.instructions // []) | map(select(
            (startswith($viejo + "/") or . == $a or . == $b) | not)))
        + [$a, $b]
      )' "$OPENCODE_JSON" > "$TMP"
    cat "$TMP" > "$OPENCODE_JSON"; rm -f "$TMP"
    c_ok "OpenCode: cortex anadido a instructions en opencode.json"
  fi
fi

# --- 8. guardar ruta -----------------------------------------------------------------
mkdir -p "$CONF_DIR"
echo "CORTEX_DIR=$CORTEX" > "$CONF_FILE"

# --- 9. git ------------------------------------------------------------------------
echo
if preguntar_sn "Usar git en el cortex (historial y sincronizacion)?" N; then
  command -v git >/dev/null || { c_err "git no esta instalado."; exit 1; }
  if [[ -z "$(git config --global user.name || true)" ]]; then
    c_err "git no tiene user.name configurado. Configuralo y vuelve a ejecutar:"
    echo "    git config --global user.name \"Tu Nombre\""
    echo "    git config --global user.email \"tu@correo\""
    exit 1
  fi
  [[ -d $CORTEX/.git ]] || git -C "$CORTEX" init -q -b main
  git -C "$CORTEX" add -A
  if ! git -C "$CORTEX" diff --cached --quiet; then
    git -C "$CORTEX" commit -q -m "ia-cortex: instalacion/actualizacion $FECHA"
    c_ok "Commit hecho"
  else
    c_info "Nada nuevo que commitear"
  fi

  if ! git -C "$CORTEX" remote get-url origin >/dev/null 2>&1; then
    if preguntar_sn "Crear repo PRIVADO en GitHub y subirlo (gh)?" N; then
      command -v gh >/dev/null || { c_err "gh no esta instalado."; exit 1; }
      echo
      c_info "Buscando posibles secretos antes de subir..."
      if grep -rInEi '(api[_-]?key|token|password|passwd|secret)[[:space:]]*["'\'']?[:=]' \
           --exclude-dir=.git "$CORTEX"; then
        c_warn "Revisa las lineas de arriba antes de subir nada."
        preguntar_sn "Subir igualmente?" N || { c_warn "No se ha subido."; exit 0; }
      else
        c_ok "No se han encontrado patrones sospechosos."
      fi
      REPO=""
      while [[ -z $REPO ]]; do
        read -r -p "Nombre del repo privado en GitHub: " REPO || exit 1
      done
      gh repo create "$REPO" --private --source="$CORTEX" --remote=origin --push
      c_ok "Subido a GitHub como $REPO (privado)."
    fi
  else
    c_info "Ya tiene remoto: $(git -C "$CORTEX" remote get-url origin). Para subir: git -C \"$CORTEX\" push"
  fi
fi

echo
c_ok "Listo. Comprueba en Claude Code con /context que aparecen INSTRUCCIONES.md e INDICE.md."
