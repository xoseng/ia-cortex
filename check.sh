#!/usr/bin/env bash
# ia-cortex - Shared Markdown memory for AI coding agents
# Copyright (C) 2026 Xosé Brais Noya García (@xoseng)
# Licensed under the GNU General Public License v3.0 or later.
# See the LICENSE file or <https://www.gnu.org/licenses/>.
# =============================================================================
#  check.sh
#  Comprueba si ia-cortex esta bien conectado y en buen estado.
#
#  - SOLO LEE: no cambia nada y no se conecta a internet.
#  - Uso: ./check.sh [ruta-del-cortex]
#  - Sale con codigo 1 si hay algun error (los avisos no cuentan).
# =============================================================================
set -uo pipefail

# --- idioma de los mensajes: --lang es|en, o el idioma del sistema ($LANG) -------
IDIOMA=en
case "${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}" in es*) IDIOMA=es ;; esac
case "${1:-}" in
  --lang)   IDIOMA="${2:-en}"; shift; shift || true ;;
  --lang=*) IDIOMA="${1#--lang=}"; shift ;;
esac
[[ $IDIOMA == es ]] || IDIOMA=en
t() { if [[ $IDIOMA == es ]]; then printf '%s' "$1"; else printf '%s' "$2"; fi; }

VERSION="2.0.1"
CONF_FILE="$HOME/.config/ia-cortex/config"
CLAUDE_DIR="$HOME/.claude"
CLAUDE_MD="$CLAUDE_DIR/CLAUDE.md"
OPENCODE_DIR="$HOME/.config/opencode"
OPENCODE_JSON="$OPENCODE_DIR/opencode.json"
OPENCODE_JSONC="$OPENCODE_DIR/opencode.jsonc"
MARCA_INI="<!-- ia-cortex:inicio -->"
MARCA_FIN="<!-- ia-cortex:fin -->"
LIMITE_INDICE=40

N_OK=0; N_AV=0; N_ER=0
ok()   { printf '  \e[32m✓\e[0m %s\n' "$*"; N_OK=$((N_OK+1)); }
av()   { printf '  \e[33m!\e[0m %s\n' "$*"; N_AV=$((N_AV+1)); }
er()   { printf '  \e[31m✗\e[0m %s\n' "$*"; N_ER=$((N_ER+1)); }
inf()  { printf '  \e[36mi\e[0m %s\n' "$*"; }
sec()  { printf '\n\e[1m%s\e[0m\n' "$*"; }
leer_conf() { [[ -f $CONF_FILE ]] && sed -n "s/^$1=//p" "$CONF_FILE" | tail -1 || true; }

# --- configuracion ------------------------------------------------------------
sec "$(t "Configuracion" "Configuration")"
CORTEX="${1:-}"
if [[ -n $CORTEX ]]; then
  CORTEX="${CORTEX%/}"
  inf "$(t "Ruta indicada a mano: $CORTEX" "Path given by hand: $CORTEX")"
elif [[ -f $CONF_FILE ]]; then
  CORTEX="$(leer_conf CORTEX_DIR)"
  if [[ -n $CORTEX ]]; then ok "$(t "Ruta guardada en $CONF_FILE: $CORTEX" "Path saved in $CONF_FILE: $CORTEX")"
  else er "$(t "$CONF_FILE no tiene CORTEX_DIR (vuelve a ejecutar el instalador)" "$CONF_FILE has no CORTEX_DIR (run the installer again)")"; fi
else
  er "$(t "No existe $CONF_FILE: ia-cortex no esta instalado (o se desinstalo)" "$CONF_FILE does not exist: ia-cortex is not installed (or was uninstalled)")"
fi
SYNC_BACKUPS="$(leer_conf SYNC_BACKUPS)"
ND="$(leer_conf RULES_TARGET)"
case "$ND" in
  my-rules|"") [[ -f $CONF_FILE ]] && inf "$(t "Normas nuevas (/ia-cortex rules add): MY-RULES.md, en todos tus equipos" "New rules (/ia-cortex rules add): MY-RULES.md, on all your machines")" ;;
  claude)      inf "$(t "Normas nuevas (/ia-cortex rules add): ~/.claude/CLAUDE.md, solo este equipo" "New rules (/ia-cortex rules add): ~/.claude/CLAUDE.md, this machine only")" ;;
  *)           av "$(t "RULES_TARGET=$ND no es valido (usa my-rules o claude)" "RULES_TARGET=$ND is not valid (use my-rules or claude)")" ;;
esac
CL="$(leer_conf CONTENT_LANG)"
[[ -n $CL ]] && inf "$(t "Idioma del contenido que escribe la IA: $CL (CONTENT_LANG)" "Language of the content the AI writes: $CL (CONTENT_LANG)")"
VER_INST="$(leer_conf VERSION)"
if [[ -z $VER_INST ]]; then
  [[ -f $CONF_FILE ]] && av "$(t "Version instalada desconocida (anterior a 2.0.0): vuelve a ejecutar el instalador" "Unknown installed version (older than 2.0.0): run the installer again")"
elif [[ $VER_INST == "$VERSION" ]]; then ok "$(t "Version $VERSION" "Version $VERSION")"
else av "$(t "Instalada la version $VER_INST y este check es de la $VERSION (vuelve a ejecutar el instalador)" "Installed version is $VER_INST and this check is $VERSION (run the installer again)")"; fi

# --- carpeta ---------------------------------------------------------------------
sec "$(t "Carpeta del cortex" "Cortex folder")"
CARPETA_OK=no
if [[ -z $CORTEX ]]; then
  er "$(t "Sin ruta: no se puede revisar la carpeta" "No path: cannot check the folder")"
elif [[ ! -d $CORTEX ]]; then
  er "$(t "No existe $CORTEX (¿se ha movido o borrado? las IAs trabajan sin cortex)" "$CORTEX does not exist (moved or deleted? the AIs are working without the cortex)")"
else
  CARPETA_OK=si
  ok "$(t "Existe $CORTEX" "$CORTEX exists")"
  for f in INSTRUCTIONS.md GUIDE.md MY-RULES.md INDEX.md; do
    [[ -f $CORTEX/$f ]] && ok "$f" || er "$(t "Falta $f" "Missing $f")"
  done
  for v in INSTRUCCIONES.md INDICE.md MIS-NORMAS.md GUIA.md temas; do
    [[ -e $CORTEX/$v ]] && er "$(t "Nombre antiguo en castellano: $v (ejecuta install.sh para migrar a ingles)" "Old Spanish name: $v (run install.sh to migrate to English)")"
  done
  if [[ -n ${CL:-} && -f $CORTEX/INSTRUCTIONS.md ]]; then
    case "$CL" in en) cln=English ;; es) cln=Spanish ;; *) cln="$CL" ;; esac
    grep -qx "Content language: $cln" "$CORTEX/INSTRUCTIONS.md" \
      || av "$(t "CONTENT_LANG=$CL no coincide con INSTRUCTIONS.md (vuelve a ejecutar install.sh para aplicarlo)" "CONTENT_LANG=$CL does not match INSTRUCTIONS.md (run install.sh again to apply it)")"
  fi
  if [[ -f $CORTEX/GUIDE.md ]]; then
    vg="$(sed -n 's/^<!-- ia-cortex:guide v\([^ ]*\) .*/\1/p' "$CORTEX/GUIDE.md" | head -1)"
    [[ -n $vg && $vg != "$VERSION" ]] && av "$(t "GUIDE.md es de la version $vg (este check es de la $VERSION)" "GUIDE.md is from version $vg (this check is $VERSION)")"
  fi
  if [[ -f $CORTEX/INSTRUCTIONS.md ]]; then
    vi="$(sed -n 's/^<!-- ia-cortex:instructions v\([^ ]*\) .*/\1/p' "$CORTEX/INSTRUCTIONS.md" | head -1)"
    if [[ -z $vi ]]; then av "$(t "INSTRUCTIONS.md es de una version antigua sin control de versiones" "INSTRUCTIONS.md is from an old version without version control")"
    elif [[ $vi != "$VERSION" ]]; then av "$(t "INSTRUCTIONS.md es de la version $vi (este check es de la $VERSION)" "INSTRUCTIONS.md is from version $vi (this check is $VERSION)")"; fi
  fi
  [[ -d $CORTEX/topics ]] || er "$(t "Falta la carpeta topics/" "Missing folder topics/")"
fi
CORTEX_CLAUDE="${CORTEX// /\\ }"

# --- Claude ------------------------------------------------------------------------
if command -v claude >/dev/null || [[ -d $CLAUDE_DIR ]]; then
  sec "Claude Code"
  if [[ ! -f $CLAUDE_MD ]]; then
    er "$(t "No existe $CLAUDE_MD: Claude no carga el cortex" "$CLAUDE_MD does not exist: Claude does not load the cortex")"
  else
    ni=$(grep -cxF "$MARCA_INI" "$CLAUDE_MD" || true)
    nf=$(grep -cxF "$MARCA_FIN" "$CLAUDE_MD" || true)
    if (( ni == 0 && nf == 0 )); then
      er "$(t "CLAUDE.md no tiene el bloque ia-cortex: Claude no carga el cortex" "CLAUDE.md has no ia-cortex block: Claude does not load the cortex")"
    elif (( ni == 1 && nf == 1 )) && \
         (( $(grep -nxF "$MARCA_INI" "$CLAUDE_MD" | cut -d: -f1) < $(grep -nxF "$MARCA_FIN" "$CLAUDE_MD" | cut -d: -f1) )); then
      ok "$(t "Marcadores del bloque correctos" "Block markers OK")"
      BLOQUE="$(awk -v i="$MARCA_INI" -v f="$MARCA_FIN" '$0==i{s=1;next} $0==f{s=0} s' "$CLAUDE_MD")"
      if [[ -n $CORTEX ]]; then
        faltan=0
        for f in INSTRUCTIONS.md MY-RULES.md INDEX.md; do
          grep -qxF "@$CORTEX_CLAUDE/$f" <<<"$BLOQUE" || faltan=1
        done
        if (( faltan )); then
          er "$(t "El bloque apunta a otra ruta:" "The block points to another path:")"; grep '^@' <<<"$BLOQUE" | sed 's/^/      /'
        else
          ok "$(t "El bloque importa INSTRUCTIONS.md, MY-RULES.md e INDEX.md de la ruta actual" "The block imports INSTRUCTIONS.md, MY-RULES.md and INDEX.md from the current path")"
        fi
      fi
    else
      er "$(t "Marcadores rotos (faltan, duplicados o desordenados):" "Broken markers (missing, duplicated or out of order):")"
      grep -nF -e "$MARCA_INI" -e "$MARCA_FIN" "$CLAUDE_MD" | sed 's/^/      /'
    fi
  fi
fi

# --- OpenCode ------------------------------------------------------------------------
if command -v opencode >/dev/null || [[ -d $OPENCODE_DIR ]]; then
  sec "OpenCode"
  RUTAS=("$CORTEX/INSTRUCTIONS.md" "$CORTEX/MY-RULES.md" "$CORTEX/INDEX.md")
  if [[ -z $CORTEX ]]; then
    er "$(t "Sin ruta del cortex: no se puede comprobar opencode.json" "No cortex path: cannot check opencode.json")"
  elif [[ -f $OPENCODE_JSONC ]]; then
    av "$(t "Usas opencode.jsonc: el instalador no lo edita, revisalo a mano" "You use opencode.jsonc: the installer does not edit it, check it by hand")"
    for r in "${RUTAS[@]}"; do
      grep -qF "\"$r\"" "$OPENCODE_JSONC" && ok "$(t "Contiene $r" "Contains $r")" || er "$(t "No contiene $r" "Does not contain $r")"
    done
  elif [[ ! -f $OPENCODE_JSON ]]; then
    er "$(t "No existe opencode.json: OpenCode no carga el cortex" "opencode.json does not exist: OpenCode does not load the cortex")"
  elif ! command -v jq >/dev/null; then
    av "$(t "Falta jq: revision aproximada (sudo pacman -S jq)" "jq missing: approximate check (install jq)")"
    for r in "${RUTAS[@]}"; do
      grep -qF "\"$r\"" "$OPENCODE_JSON" && ok "$(t "Contiene $r" "Contains $r")" || er "$(t "No contiene $r" "Does not contain $r")"
    done
  elif ! jq empty "$OPENCODE_JSON" 2>/dev/null; then
    er "$(t "opencode.json no es JSON valido" "opencode.json is not valid JSON")"
  else
    tipo="$(jq -r '.instructions | type' "$OPENCODE_JSON")"
    if [[ $tipo == null ]]; then
      er "$(t "opencode.json no tiene \"instructions\": OpenCode no carga el cortex" "opencode.json has no \"instructions\": OpenCode does not load the cortex")"
    elif [[ $tipo != array ]]; then
      er "$(t "\"instructions\" deberia ser una lista y es: $tipo" "\"instructions\" should be a list and is: $tipo")"
    else
      for r in "${RUTAS[@]}"; do
        jq -e --arg r "$r" '.instructions | index($r) != null' "$OPENCODE_JSON" >/dev/null \
          && ok "$(t "instructions contiene $r" "instructions contains $r")" || er "$(t "instructions no contiene $r" "instructions does not contain $r")"
      done
    fi
  fi
fi

# --- comando /ia-cortex ----------------------------------------------------------------
sec "$(t "Comando /ia-cortex" "/ia-cortex command")"
hay_ia=0
for par in "claude:$CLAUDE_DIR" "opencode:$OPENCODE_DIR"; do
  ia="${par%%:*}"; dir="${par#*:}"
  [[ $ia == claude ]] && { command -v claude >/dev/null || [[ -d $dir ]] || continue; }
  [[ $ia == opencode ]] && { command -v opencode >/dev/null || [[ -d $dir ]] || continue; }
  hay_ia=1; c="$dir/commands/ia-cortex.md"
  if [[ ! -f $c ]]; then av "$(t "$ia: falta el comando /ia-cortex (vuelve a ejecutar el instalador)" "$ia: the /ia-cortex command is missing (run the installer again)")"
  elif ! grep -q 'ia-cortex:comando' "$c"; then av "$(t "$ia: hay un ia-cortex.md que no es de ia-cortex" "$ia: there is an ia-cortex.md that is not from ia-cortex")"
  elif [[ -n $CORTEX && -f $CORTEX/scripts/ia-cortex.md ]] && ! cmp -s "$c" "$CORTEX/scripts/ia-cortex.md"; then
    av "$(t "$ia: el comando /ia-cortex es de otra version (vuelve a ejecutar el instalador)" "$ia: the /ia-cortex command is from another version (run the installer again)")"
  else ok "$(t "$ia: comando /ia-cortex instalado" "$ia: /ia-cortex command installed")"; fi
done
(( hay_ia )) || inf "$(t "Ni Claude ni OpenCode detectados" "Neither Claude nor OpenCode detected")"

# --- indices y notas (por niveles) ----------------------------------------------------
LIMITE_AVISO=30
sin_comentarios() { awk '/<!--/{c=1} !c{print} /-->/{c=0}' "$1"; }
if [[ $CARPETA_OK == si && -f $CORTEX/INDEX.md ]]; then
  sec "$(t "Indices y notas" "Indexes and notes")"
  declare -A ENLAZADO=()
  INDICES=("$CORTEX/INDEX.md")
  [[ -d $CORTEX/topics ]] && while IFS= read -r i; do INDICES+=("$i"); done \
    < <(find "$CORTEX/topics" -type f -name INDEX.md | sort)
  rotos=0; grandes=0
  for idx in "${INDICES[@]}"; do
    base="$(dirname "$idx")"; rel_idx="${idx#"$CORTEX"/}"
    n=$(sin_comentarios "$idx" | grep -c '^[[:space:]]*- ' || true)
    if   (( n > LIMITE_INDICE )); then er "$(t "$rel_idx: $n entradas (maximo $LIMITE_INDICE): agrupa en areas o subareas" "$rel_idx: $n entries (max $LIMITE_INDICE): group into areas or sub-areas")"; grandes=1
    elif (( n > LIMITE_AVISO ));  then av "$(t "$rel_idx: $n entradas (a partir de $LIMITE_AVISO conviene agrupar)" "$rel_idx: $n entries (over $LIMITE_AVISO it is worth grouping)")"; grandes=1; fi
    while IFS= read -r destino; do
      [[ -z $destino ]] && continue
      abs="$(realpath -m "$base/$destino")"
      if [[ -f $abs ]]; then ENLAZADO["$abs"]=1
      else er "$(t "$rel_idx enlaza a algo que no existe: $destino" "$rel_idx links to something that does not exist: $destino")"; rotos=1; fi
    done < <(sin_comentarios "$idx" | grep -o '](\([^)]*\.md\))' | sed 's/^](//; s/)$//')
  done
  (( grandes )) || ok "$(t "${#INDICES[@]} indice(s), todos por debajo de $LIMITE_AVISO entradas" "${#INDICES[@]} index(es), all under $LIMITE_AVISO entries")"
  (( rotos ))   || ok "$(t "Todos los enlaces de los indices apuntan a ficheros que existen" "Every index link points to an existing file")"

  sueltas=0; sin_idx=0; hondas=0; nombres=0; total_notas=0
  if [[ -d $CORTEX/topics ]]; then
    # carpetas con notas: necesitan INDEX.md, y ese indice debe estar enlazado
    while IFS= read -r d; do
      [[ -z "$(find "$d" -maxdepth 1 -type f -name '*.md' ! -name INDEX.md -print -quit)" && \
         -z "$(find "$d" -mindepth 1 -maxdepth 1 -type d -print -quit)" ]] && continue
      rel="${d#"$CORTEX"/}"
      if [[ ! -f $d/INDEX.md ]]; then er "$(t "Carpeta sin INDEX.md: $rel/" "Folder without INDEX.md: $rel/")"; sin_idx=1
      elif [[ -z ${ENLAZADO["$(realpath -m "$d/INDEX.md")"]+x} ]]; then av "$(t "$rel/INDEX.md no esta enlazado desde el indice de arriba" "$rel/INDEX.md is not linked from the index above")"; sin_idx=1; fi
      prof=$(tr -cd '/' <<<"${rel#topics}" | wc -c)
      (( prof > 2 )) && { av "$(t "Mas de 2 niveles de carpetas: $rel/" "More than 2 folder levels: $rel/")"; hondas=1; }
    done < <(find "$CORTEX/topics" -mindepth 1 -type d | sort)
    # notas: enlazadas desde algun indice y con nombre limpio
    while IFS= read -r nota; do
      total_notas=$((total_notas+1)); rel="${nota#"$CORTEX"/}"
      [[ -n ${ENLAZADO["$(realpath -m "$nota")"]+x} ]] || { av "$(t "Nota sin entrada en ningun indice: $rel" "Note with no entry in any index: $rel")"; sueltas=1; }
      [[ "${rel#topics/}" =~ [[:space:]A-Z] ]] && nombres=$((nombres+1))
    done < <(find "$CORTEX/topics" -type f -name '*.md' ! -name INDEX.md | sort)
  fi
  (( nombres )) && av "$(t "$nombres nota(s) con espacios o mayusculas en el nombre (mejor minusculas-con-guiones)" "$nombres note(s) with spaces or capitals in the name (better lowercase-with-hyphens)")"
  (( sueltas + sin_idx + hondas + nombres )) || ok "$(t "$total_notas nota(s): todas indexadas y bien organizadas" "$total_notas note(s): all indexed and well organized")"

  # cabecera de las notas: --- / updated / status / ---
  sin_cab=0; obsoletas=0; malas=0
  if [[ -d $CORTEX/topics ]]; then
    while IFS= read -r nota; do
      rel="${nota#"$CORTEX"/}"
      cab="$(awk 'NR==1 && $0!="---"{exit} NR>1 && $0=="---"{exit} NR>1{print}' "$nota")"
      est="$(sed -n 's/^status:[[:space:]]*//p' <<<"$cab" | tr -d '[:space:]')"
      if [[ -z $cab || -z $est ]] || ! grep -q '^updated:' <<<"$cab"; then
        av "$(t "Nota sin cabecera (updated/status): $rel" "Note without header (updated/status): $rel")"; sin_cab=1
      else
        case "$est" in
          verified|pending) ;;
          obsolete) av "$(t "Nota marcada como obsoleta (¿borrarla?): $rel" "Note marked obsolete (delete it?): $rel")"; obsoletas=1 ;;
          *) av "$(t "status no valido en $rel: $est (verified, pending u obsolete)" "Invalid status in $rel: $est (verified, pending or obsolete)")"; malas=1 ;;
        esac
      fi
    done < <(find "$CORTEX/topics" -type f -name '*.md' ! -name INDEX.md | sort)
  fi
  (( total_notas == 0 )) || (( sin_cab + obsoletas + malas )) || ok "$(t "Todas las notas tienen cabecera y ninguna esta obsoleta" "Every note has a header and none is obsolete")"

  # lo que se carga en cada sesion. Calibrado con /context de Claude Code
  # (v2.0.0: INSTRUCTIONS.md 466, MY-RULES.md 17, INDEX.md 16 tokens): Claude no
  # cuenta los comentarios <!-- -->, suma ~10 tokens por fichero, e ingles
  # ~2,87 caracteres/token; castellano ~2,19 (v1: 1645 bytes -> 760 tokens).
  ratio_contenido=219; [[ ${CL:-en} == en ]] && ratio_contenido=287
  tok=0
  for f in INSTRUCTIONS.md MY-RULES.md INDEX.md; do
    [[ -f $CORTEX/$f ]] || continue
    r=$ratio_contenido; [[ $f == INSTRUCTIONS.md ]] && r=287
    b=$(sin_comentarios "$CORTEX/$f" | wc -c)
    tok=$(( tok + b * 100 / r + 10 ))
  done
  if (( tok > 2000 )); then av "$(t "Carga fija del cortex: ~$tok tokens por sesion (recomendado < 2000): acorta MY-RULES.md o el indice" "Cortex fixed load: ~$tok tokens per session (recommended < 2000): shorten MY-RULES.md or the index")"
  else ok "$(t "Carga fija del cortex: ~$tok tokens por sesion (exacto en Claude con /context)" "Cortex fixed load: ~$tok tokens per session (exact in Claude with /context)")"; fi
fi

# --- git ------------------------------------------------------------------------------
if [[ $CARPETA_OK == si ]]; then
  sec "$(t "Git y seguridad" "Git and security")"
  if ! command -v git >/dev/null || [[ ! -d $CORTEX/.git ]]; then
    av "$(t "El cortex no usa git: sin historial ni copia fuera de este equipo" "The cortex does not use git: no history and no copy outside this machine")"
  else
    g() { git -C "$CORTEX" "$@"; }
    cambios=$(g status --porcelain | wc -l)
    (( cambios == 0 )) && ok "$(t "Sin cambios pendientes de commit" "No changes pending commit")" \
                       || av "$(t "$cambios fichero(s) con cambios sin commit" "$cambios file(s) with uncommitted changes")"

    if ! g remote get-url origin >/dev/null 2>&1; then
      av "$(t "Sin remoto: no hay copia fuera de este equipo" "No remote: no copy outside this machine")"
    elif ! g rev-parse --abbrev-ref '@{u}' >/dev/null 2>&1; then
      av "$(t "La rama no tiene upstream configurado (git push -u origin main)" "The branch has no upstream (git push -u origin main)")"
    else
      read -r detras delante < <(g rev-list --left-right --count '@{u}...HEAD')
      (( delante == 0 )) && ok "$(t "Todo subido a $(g remote get-url origin)" "Everything pushed to $(g remote get-url origin)")" \
                         || av "$(t "$delante commit(s) sin subir (scripts/sync.sh)" "$delante commit(s) not pushed (scripts/sync.sh)")"
      (( detras == 0 )) || av "$(t "$detras commit(s) del remoto sin bajar (scripts/sync.sh)" "$detras remote commit(s) not pulled (scripts/sync.sh)")"
      inf "$(t "Segun la ultima sincronizacion; lo hecho desde otro equipo no se ve hasta hacer sync" "As of the last sync; work from another machine is not visible until you sync")"
    fi

    hook="$CORTEX/.git/hooks/pre-push"
    hp="$(g config --get core.hooksPath || true)"
    if [[ -n $hp ]]; then
      er "$(t "git usa core.hooksPath=$hp: el hook de secretos de ia-cortex NO se ejecuta" "git uses core.hooksPath=$hp: the ia-cortex secrets hook does NOT run")"
    elif [[ ! -f $hook ]]; then
      if g remote get-url origin >/dev/null 2>&1; then er "$(t "Falta el hook pre-push de secretos (vuelve a ejecutar el instalador)" "Secrets pre-push hook missing (run the installer again)")"
      else av "$(t "Falta el hook pre-push de secretos (vuelve a ejecutar el instalador)" "Secrets pre-push hook missing (run the installer again)")"; fi
    elif ! grep -q '^# ia-cortex pre-push' "$hook"; then
      av "$(t "Hay un hook pre-push que no es de ia-cortex: no revisa secretos del cortex" "There is a pre-push hook that is not from ia-cortex: cortex secrets are not checked")"
    elif [[ ! -x $hook ]]; then
      er "$(t "El hook pre-push no es ejecutable (chmod +x $hook)" "The pre-push hook is not executable (chmod +x $hook)")"
    else
      ok "$(t "Hook pre-push de secretos activo" "Secrets pre-push hook active")"
    fi
    command -v gitleaks >/dev/null && ok "$(t "gitleaks instalado (revision completa)" "gitleaks installed (full check)")" \
      || av "$(t "gitleaks no instalado: el hook hace una revision basica (sudo pacman -S gitleaks)" "gitleaks not installed: the hook does a basic check (install gitleaks)")"

    en_git=$(g ls-files backup-configs | wc -l)
    ignorado=no; grep -qxF 'backup-configs/' "$CORTEX/.gitignore" 2>/dev/null && ignorado=si
    case "$SYNC_BACKUPS" in
      no) if [[ $ignorado == si && $en_git -eq 0 ]]; then ok "$(t "backup-configs/ fuera de git (elegiste no subirlo)" "backup-configs/ kept out of git (you chose not to push it)")"
          else er "$(t "Elegiste no subir backup-configs/ pero esta en git o falta en .gitignore (vuelve a ejecutar el instalador)" "You chose not to push backup-configs/ but it is in git or missing from .gitignore (run the installer again)")"; fi ;;
      si) ok "$(t "backup-configs/ se sube a git (elegiste subirlo; el hook lo revisa)" "backup-configs/ is pushed to git (you chose so; the hook checks it)")" ;;
      *)  av "$(t "Sin decidir si backup-configs/ se sube a git (vuelve a ejecutar el instalador)" "Not decided whether backup-configs/ goes to git (run the installer again)")" ;;
    esac
  fi
fi

# --- tamano ----------------------------------------------------------------------------
if [[ $CARPETA_OK == si && -d $CORTEX/backup-configs ]]; then
  sec "Backups"
  copias=$(find "$CORTEX/backup-configs" -mindepth 2 -maxdepth 2 -type d | wc -l)
  max="$(leer_conf BACKUP_MAX_MB)"; [[ $max =~ ^[0-9]+$ ]] || max=50
  kb=$(du -sk "$CORTEX/backup-configs" | cut -f1)
  if (( kb > max * 1024 )); then
    tam="$(du -sh "$CORTEX/backup-configs" | cut -f1)"
    av "$(t "backup-configs/ ocupa $tam y el limite es $max MB ($copias carpetas de fecha)" "backup-configs/ uses $tam and the limit is $max MB ($copias date folders)")"
  else
    tam="$(du -sh "$CORTEX/backup-configs" | cut -f1)"
    ok "$(t "backup-configs/: $tam de $max MB ($copias carpetas de fecha)" "backup-configs/: $tam of $max MB ($copias date folders)")"
  fi
fi

# --- resumen ---------------------------------------------------------------------------
echo
printf "\e[1m$(t 'Resumen:' 'Summary:')\e[0m $(t '%d bien, %d aviso(s), %d error(es)' '%d ok, %d warning(s), %d error(s)')\n" "$N_OK" "$N_AV" "$N_ER"
(( N_ER == 0 ))
