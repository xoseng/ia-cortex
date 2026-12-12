#!/usr/bin/env bash
# =============================================================================
#  tests/run.sh: automated tests for ia-cortex
#  tests/run.sh: pruebas automáticas de ia-cortex
#
#  Each test uses a temporary HOME (mktemp -d): your real config is NEVER touched.
#  Cada prueba usa un HOME temporal (mktemp -d): NUNCA toca tu configuración real.
#
#  Usage / uso:  tests/run.sh            (all / todas)
#                tests/run.sh sync       (only those containing / solo las que contienen "sync")
#  Requirements: bash, git, jq. Exits with code 1 if any test fails.
#  Requisitos: bash, git, jq. Sale con código 1 si falla alguna prueba.
# =============================================================================
set -uo pipefail

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FILTRO="${1:-}"
export LANG=C LC_ALL=C GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@test \
       GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@test
for c in git jq; do command -v $c >/dev/null || { echo "Falta $c / $c missing"; exit 2; }; done

PASAN=0; FALLAN=0; FALLOS=(); PRUEBA=""
verde() { printf '\e[32m%s\e[0m\n' "$*"; }
rojo()  { printf '\e[31m%s\e[0m\n' "$*"; }
limpio() { sed 's/\x1b\[[0-9;]*m//g'; }

si()    { if eval "$2"; then PASAN=$((PASAN+1)); else FALLAN=$((FALLAN+1)); FALLOS+=("$PRUEBA: $1"); rojo "    ✗ $1"; fi; }
igual() { if [[ "$2" == "$3" ]]; then PASAN=$((PASAN+1)); else FALLAN=$((FALLAN+1)); FALLOS+=("$PRUEBA: $1 (esperado '$3', obtenido '$2')"); rojo "    ✗ $1: esperado '$3', obtenido '$2'"; fi; }

# clean environment: temporary HOME with Claude and OpenCode "installed"
# entorno limpio: HOME temporal con Claude y OpenCode "instalados"
entorno() {
  T="$(mktemp -d)"; export HOME="$T/home"
  mkdir -p "$HOME/.claude" "$HOME/.config/opencode"
  printf '# Mis normas\n- Responder en castellano\n' > "$HOME/.claude/CLAUDE.md"
  echo '{"instructions":["foo.md"]}' > "$HOME/.config/opencode/opencode.json"
  git config --global user.name test; git config --global user.email test@test
  git config --global init.defaultBranch main
  C="$T/cortex"
}
# install answering with the given lines (path included)
# instalar respondiendo con las líneas dadas (ruta incluida)
inst()  { printf '%s\n' "$@" | bash "$RAIZ/install.sh" 2>&1 | limpio; }
desi()  { printf '%s\n' "$@" | bash "$RAIZ/uninstall.sh" 2>&1 | limpio; }
check() { bash "$RAIZ/check.sh" "$@" 2>&1 | limpio; }
# check_tiene <regex>: like "check | grep -q" but reading the whole output
# (grep -q closes the pipe early and, with pipefail, check would fail with SIGPIPE)
# check_tiene <regex>: como "check | grep -q" pero leyendo toda la salida
# (grep -q cierra la tubería antes y, con pipefail, check fallaría por SIGPIPE)
check_tiene() { local o; o="$(check)"; grep -E -- "$1" <<<"$o" >/dev/null; }
check_rc() { bash "$RAIZ/check.sh" "$@" >/dev/null 2>&1; echo $?; }
nota()  { mkdir -p "$(dirname "$1")"; printf -- '---\nupdated: 2026-12-07\nstatus: verified\n---\n%s\n' "${2:-x}" > "$1"; }

prueba() { PRUEBA="$1"; [[ -z $FILTRO || $1 == *"$FILTRO"* ]] || return 1; echo "• $1"; return 0; }

# =============================================================================
if prueba "versiones"; then
  v_inst="$(sed -n 's/^VERSION="\(.*\)"/\1/p' "$RAIZ/install.sh")"
  for f in uninstall.sh check.sh sync.sh update.sh agents.sh scan.sh manual.sh; do
    igual "VERSION de $f" "$(sed -n 's/^VERSION="\(.*\)"/\1/p' "$RAIZ/$f")" "$v_inst"
  done
  igual "version de ia-cortex.md" "$(sed -n 's/.*ia-cortex:comando v\([0-9.]*\).*/\1/p' "$RAIZ/ia-cortex.md")" "$v_inst"
  si "la ayuda del comando muestra la misma version" "grep -q \"ia-cortex v$v_inst \" '$RAIZ/ia-cortex.md'"
  for f in "$RAIZ"/flows/*.md; do igual "version de flows/${f##*/}" "$(sed -n 's/.*ia-cortex:flow v\([0-9.]*\).*/\1/p' "$f")" "$v_inst"; done
  for f in "$RAIZ"/agent-templates/*.md; do igual "version de agent-templates/${f##*/}" "$(sed -n 's/.*ia-cortex:agent-template v\([0-9.]*\).*/\1/p' "$f")" "$v_inst"; done
  igual "ayuda en los dos idiomas con esa version" "$(grep -c "^ia-cortex v$v_inst " "$RAIZ/ia-cortex.md")" 2
  for f in install.sh uninstall.sh check.sh sync.sh update.sh agents.sh scan.sh manual.sh tests/run.sh; do
    si "$f es ejecutable (./$f)" "[[ -x '$RAIZ/$f' ]]"
  done
fi

if prueba "cabecera yaml del comando"; then
  # Header between the first two "---". An unquoted value cannot contain
  # ": " (YAML reads it as another key and OpenCode/GitHub fail to parse it).
  # Cabecera entre los dos primeros "---". Un valor sin comillas no puede llevar
  # ": " (YAML lo toma como otra clave y OpenCode/GitHub fallan al leerlo).
  cab="$(awk 'NR==1 && $0=="---"{c=1; next} c && $0=="---"{exit} c' "$RAIZ/ia-cortex.md")"
  si "ia-cortex.md tiene cabecera con description" "grep -q '^description:' <<<\"\$cab\""
  malas="$(grep -E '^[A-Za-z_-]+: [^\"'"'"'].*: ' <<<"$cab" || true)"
  igual "valores con ': ' van entre comillas" "$malas" ""
fi

if prueba "datos personales"; then
  # Published repo files (without .git, LICENSE or the local word list)
  # Ficheros publicados del repo (sin .git, LICENSE ni la lista local de palabras)
  mapfile -t PUB < <(find "$RAIZ" -type f ! -path '*/.git/*' ! -name personal-strings.txt ! -name personal-strings.example.txt ! -name LICENSE | sort)
  ips="$(grep -noE '\b(192\.168|10\.[0-9]{1,3}|172\.(1[6-9]|2[0-9]|3[01]))\.[0-9]{1,3}\.[0-9]{1,3}\b' "${PUB[@]}" || true)"
  igual "sin IPs privadas reales (usar 192.0.2.x, RFC 5737)" "$ips" ""
  # Local list, NOT published: tests/personal-strings.txt (one word per line)
  # Lista local, NO publicada: tests/personal-strings.txt (una palabra por línea)
  if [[ -f $RAIZ/tests/personal-strings.txt ]]; then
    while IFS= read -r w; do
      [[ -z $w || $w == \#* ]] && continue
      hit="$(grep -rliF -- "$w" "${PUB[@]}" || true)"
      igual "no aparece '$w'" "$hit" ""
    done < "$RAIZ/tests/personal-strings.txt"
    si "personal-strings.txt no esta en git" "! git -C '$RAIZ' ls-files --error-unmatch tests/personal-strings.txt >/dev/null 2>&1"
  fi
fi

if prueba "instalacion nueva"; then
  entorno; out="$(inst "$C" s n)"
  for f in INSTRUCTIONS.md GUIDE.md MY-RULES.md INDEX.md README.md; do si "existe $f" "[[ -f '$C/$f' ]]"; done
  si "scripts copiados" "[[ -x '$C/scripts/install.sh' && -x '$C/scripts/uninstall.sh' && -x '$C/scripts/check.sh' && -x '$C/scripts/sync.sh' && -f '$C/scripts/ia-cortex.md' ]]"
  igual "imports en CLAUDE.md" "$(grep -c "^@$C/\(INSTRUCTIONS\|MY-RULES\|INDEX\).md$" "$HOME/.claude/CLAUDE.md")" 3
  si "CLAUDE.md conserva lo anterior" "grep -q 'Responder en castellano' '$HOME/.claude/CLAUDE.md'"
  igual "rutas OpenCode" "$(jq -c '.instructions|length' "$HOME/.config/opencode/opencode.json")" 4
  si "comando en Claude y OpenCode" "[[ -f '$HOME/.claude/commands/ia-cortex.md' && -f '$HOME/.config/opencode/commands/ia-cortex.md' ]]"
  si "config completa" "grep -q '^VERSION=' '$HOME/.config/ia-cortex/config' && grep -q '^CONTENT_LANG=en' '$HOME/.config/ia-cortex/config'"
  si "backup previo de CLAUDE.md" "ls '$C'/backup-configs/claude/*/CLAUDE.md >/dev/null"
  igual "check sin errores" "$(check_rc)" 0
fi

if prueba "reinstalacion"; then
  entorno; inst "$C" s n >/dev/null; out="$(inst "$C" s n)"
  si "reinstalacion detectada" "grep -q 'same as installed' <<<\"\$out\""
  igual "un solo bloque" "$(grep -c 'ia-cortex:inicio' "$HOME/.claude/CLAUDE.md")" 1
  igual "rutas OpenCode sin duplicar" "$(jq -c '.instructions|length' "$HOME/.config/opencode/opencode.json")" 4
  si "INSTRUCTIONS al dia" "grep -q 'INSTRUCTIONS.md already up to date' <<<\"\$out\""
fi

if prueba "dry-run"; then
  entorno; cp "$HOME/.claude/CLAUDE.md" "$T/antes"
  out="$(printf '%s\n' "$C" | bash "$RAIZ/install.sh" --dry-run 2>&1 | limpio)"
  si "muestra el plan" "grep -q '^PLAN' <<<\"\$out\""
  si "no crea el cortex" "[[ ! -e '$C' ]]"
  si "no toca CLAUDE.md" "cmp -s '$T/antes' '$HOME/.claude/CLAUDE.md'"
fi

if prueba "rutas especiales"; then
  entorno; R="$T/Mis Docs/a&b|c"; inst "$R" s n >/dev/null
  si "espacios escapados en Claude" "grep -qF '@$T/Mis\\ Docs/a&b|c/INDEX.md' '$HOME/.claude/CLAUDE.md'"
  si "ruta sin escapar en OpenCode" "jq -e --arg r '$R/INDEX.md' '.instructions|index(\$r)!=null' '$HOME/.config/opencode/opencode.json' >/dev/null"
  si "ruta en INSTRUCTIONS" "grep -qxF 'Cortex path: $R' '$R/INSTRUCTIONS.md'"
  entorno; out="$(inst "$T/mal\\ruta")"
  si "barra invertida rechazada" "grep -q 'cannot contain' <<<\"\$out\" && [[ ! -e '$T/mal\\ruta' ]]"
fi

if prueba "marcadores rotos"; then
  entorno; inst "$C" s n >/dev/null
  sed -i '/ia-cortex:fin/d' "$HOME/.claude/CLAUDE.md"; cp "$HOME/.claude/CLAUDE.md" "$T/antes"
  out="$(inst "$C" s n)"; si "instalador se para" "grep -q 'markers in .* are broken' <<<\"\$out\""
  si "instalador no toca CLAUDE.md" "cmp -s '$T/antes' '$HOME/.claude/CLAUDE.md'"
  out="$(desi s)"; si "desinstalador se para" "grep -q 'are broken' <<<\"\$out\""
  si "desinstalador no toca CLAUDE.md" "cmp -s '$T/antes' '$HOME/.claude/CLAUDE.md'"
  igual "check da error" "$(check_rc)" 1
fi

if prueba "norma bak"; then
  entorno; printf '# n\n- Copia (.bak) antes de editar\n- Si ia-cortex activo en backup-configs; si no, .bak\n- Otra\n' > "$HOME/.claude/CLAUDE.md"
  inst "$C" s s n >/dev/null
  si "borra la norma antigua" "! grep -q 'Copia (.bak)' '$HOME/.claude/CLAUDE.md'"
  si "conserva la que menciona ia-cortex" "grep -q 'Si ia-cortex activo' '$HOME/.claude/CLAUDE.md'"
  si "conserva el resto" "grep -q '^- Otra' '$HOME/.claude/CLAUDE.md'"
fi

if prueba "opencode"; then
  entorno; echo '{roto' > "$HOME/.config/opencode/opencode.json"; cp "$HOME/.config/opencode/opencode.json" "$T/antes"
  inst "$C" s n >/dev/null; si "JSON roto: no se toca" "cmp -s '$T/antes' '$HOME/.config/opencode/opencode.json'"
  entorno; echo '{"instructions":"foo.md"}' > "$HOME/.config/opencode/opencode.json"; cp "$HOME/.config/opencode/opencode.json" "$T/antes"
  inst "$C" s n >/dev/null; si "instructions no es lista: no se toca" "cmp -s '$T/antes' '$HOME/.config/opencode/opencode.json'"
  entorno; inst "$C" s n >/dev/null; inst "$T/otro" s n >/dev/null
  si "cambio de ruta: quita la vieja" "! grep -q '$C/' '$HOME/.config/opencode/opencode.json'"
  si "cambio de ruta: conserva foo.md" "jq -e '.instructions|index(\"foo.md\")!=null' '$HOME/.config/opencode/opencode.json' >/dev/null"
fi

if prueba "migracion v1"; then
  entorno
  # cortex in the v1 format (Spanish names) in git
  # cortex con el formato de la v1 (nombres en castellano) en git
  mkdir -p "$C/temas" "$C/backup-configs" "$C/scripts"
  printf '# ia-cortex: instrucciones\nRuta del cortex: %s\n' "$C" > "$C/INSTRUCCIONES.md"
  printf '# Indice\n- [Equipos](temas/equipos.md): servidores\n' > "$C/INDICE.md"
  printf '# Equipos\n| Router | 192.0.2.10 |\n' > "$C/temas/equipos.md"
  git -C "$C" init -q && git -C "$C" add -A && git -C "$C" commit -qm "v1"
  mkdir -p "$HOME/.config/ia-cortex"; echo "CORTEX_DIR=$C" > "$HOME/.config/ia-cortex/config"
  printf '\n<!-- ia-cortex:inicio -->\n@%s/INSTRUCCIONES.md\n@%s/INDICE.md\n<!-- ia-cortex:fin -->\n' "$C" "$C" >> "$HOME/.claude/CLAUDE.md"
  jq --arg a "$C/INSTRUCCIONES.md" --arg b "$C/INDICE.md" '.instructions += [$a,$b]' "$HOME/.config/opencode/opencode.json" > "$T/o" && cat "$T/o" > "$HOME/.config/opencode/opencode.json"
  out="$(inst "$C" s s n s n)"
  si "plan anuncia la migracion" "grep -q 'old Spanish names' <<<\"\$out\""
  si "version 1.x -> 2" "grep -q '1.x (sin version) ->' <<<\"\$out\""
  for v in INSTRUCCIONES.md INDICE.md temas; do si "ya no existe $v" "[[ ! -e '$C/$v' ]]"; done
  si "nota en topics/" "[[ -f '$C/topics/equipos.md' ]]"
  si "enlace del indice actualizado" "grep -q '](topics/equipos.md)' '$C/INDEX.md'"
  igual "historial conservado (git log --follow)" "$(git -C "$C" log --oneline --follow -- topics/equipos.md | wc -l | tr -d ' ')" 2
  si "OpenCode sin nombres viejos" "! grep -qE 'INSTRUCCIONES|INDICE' '$HOME/.config/opencode/opencode.json'"
  si "Claude sin nombres viejos" "! grep -qE 'INSTRUCCIONES|INDICE' '$HOME/.claude/CLAUDE.md'"
  si "copia de INSTRUCCIONES.md" "ls '$C'/backup-configs/ia-cortex/*/INSTRUCCIONES.md >/dev/null"
  si "check sin nombres antiguos" "! check | grep -q 'Old Spanish name'"
fi

if prueba "version mas antigua"; then
  entorno; inst "$C" s n >/dev/null; sed -i 's/^VERSION=.*/VERSION=9.9.9/' "$HOME/.config/ia-cortex/config"
  out="$(inst "$C" n)"; si "avisa de version mas antigua" "grep -q 'OLDER version' <<<\"\$out\""
fi

if prueba "git y secretos"; then
  entorno; inst "$C" s s n s n >/dev/null
  si "hook instalado" "[[ -x '$C/.git/hooks/pre-push' ]] && grep -q '^# ia-cortex pre-push' '$C/.git/hooks/pre-push'"
  si "backup-configs fuera de git" "grep -qx 'backup-configs/' '$C/.gitignore' && [[ -z \"\$(git -C '$C' ls-files backup-configs)\" ]]"
  git init -q --bare "$T/remoto.git"; git -C "$C" remote add origin "$T/remoto.git"
  si "push limpio permitido" "git -C '$C' push -q origin main &>/dev/null"
  for s in 'db_password = SuperSecreta123' "token ghp_$(printf 'a%.0s' {1..36})" '-----BEGIN OPENSSH PRIVATE KEY-----'; do
    echo "$s" > "$C/topics/x.md"; git -C "$C" add -A; git -C "$C" commit -qm s
    si "push bloqueado: ${s:0:20}" "! git -C '$C' push -q origin main &>/dev/null"
    git -C "$C" reset -q --hard HEAD~1
  done
  echo "The NAS password is in /etc/example/credentials/nas" > "$C/topics/y.md"; git -C "$C" add -A; git -C "$C" commit -qm y
  si "mencion sin valor: no es falso positivo" "git -C '$C' push -q origin main &>/dev/null"
fi

if prueba "github sin sesion"; then
  entorno; mkdir -p "$T/bin"; printf '#!/bin/sh\n[ "$1 $2" = "auth status" ] && exit 1\necho "$*" >> %s/gh.log\n' "$T" > "$T/bin/gh"; chmod +x "$T/bin/gh"
  out="$(printf '%s\n' "$C" s s n s s | PATH="$T/bin:$PATH" bash "$RAIZ/install.sh" 2>&1 | limpio)"
  si "pide gh auth login" "grep -q 'gh auth login' <<<\"\$out\""
  si "no llama a gh repo create" "[[ ! -f '$T/gh.log' ]]"
fi

if prueba "backups"; then
  entorno; inst "$C" s n >/dev/null; sleep 1; inst "$C" s n >/dev/null; sleep 1; inst "$C" s n >/dev/null
  igual "sin duplicados (1 copia de CLAUDE.md por version)" "$(ls "$C"/backup-configs/claude/*/CLAUDE.md | wc -l | tr -d ' ')" 2
  echo "- nueva" >> "$HOME/.claude/CLAUDE.md"; sleep 1; inst "$C" s n >/dev/null
  igual "cambio = copia nueva" "$(ls "$C"/backup-configs/claude/*/CLAUDE.md | wc -l | tr -d ' ')" 3
  inst "$C" s n >/dev/null; inst "$C" s n >/dev/null
  si "mismo segundo: carpetas distintas" "! ls -d '$C'/backup-configs/claude/*/ | sort | uniq -d | grep -q ."
  sed -i 's/^BACKUP_MAX_MB=.*/BACKUP_MAX_MB=1/' "$HOME/.config/ia-cortex/config"; mkdir -p "$HOME/.claude/skills/g"
  for i in 1 2 3 4; do head -c 400000 /dev/urandom > "$HOME/.claude/skills/g/d.bin"; sleep 1; inst "$C" s n >/dev/null; done
  si "limite de tamano respetado" "(( \$(du -sk '$C/backup-configs' | cut -f1) <= 1024 ))"
  si "se conserva la ultima copia" "cmp -s \"\$(ls -d '$C'/backup-configs/claude/*/skills | sort | tail -1)/g/d.bin\" '$HOME/.claude/skills/g/d.bin'"
fi

if prueba "sync"; then
  entorno; A="$T/portatil"; B="$T/sobremesa"
  inst "$A" s s n s n >/dev/null; git init -q --bare "$T/gh.git"; git -C "$A" remote add origin "$T/gh.git"
  out="$(bash "$RAIZ/sync.sh" "$A" 2>&1 | limpio)"; si "primera subida" "grep -q 'Pushed 1' <<<\"\$out\""
  git clone -q "$T/gh.git" "$B"; cp "$A/.git/hooks/pre-push" "$B/.git/hooks/"
  nota "$A/topics/router.md" Router; echo "- [Router](topics/router.md): router" >> "$A/INDEX.md"
  printf 's\n' | bash "$RAIZ/sync.sh" "$A" >/dev/null 2>&1; bash "$RAIZ/sync.sh" "$B" >/dev/null 2>&1
  si "la nota llega al otro equipo" "[[ -f '$B/topics/router.md' ]]"
  echo "- [Red](topics/red.md): red" >> "$A/INDEX.md"; echo "- [NAS](topics/nas.md): nas" >> "$B/INDEX.md"
  printf 's\n' | bash "$RAIZ/sync.sh" "$A" >/dev/null 2>&1
  out="$(printf 's\n' | bash "$RAIZ/sync.sh" "$B" 2>&1 | limpio)"
  si "conflicto detectado" "grep -q 'CONFLICT' <<<\"\$out\""
  out="$(bash "$RAIZ/sync.sh" "$B" 2>&1 | limpio)"; si "sync a medias explicado" "grep -q 'half-done' <<<\"\$out\""
  git -C "$B" rebase --abort; si "abort deja el arbol limpio" "[[ -z \"\$(git -C '$B' status --porcelain)\" ]]"
  echo z > "$A/topics/z.md"; out="$(printf 'n\n' | bash "$RAIZ/sync.sh" "$A" 2>&1 | limpio)"
  si "sin OK no sincroniza" "grep -q 'Nothing was changed' <<<\"\$out\""
fi

if prueba "check indices"; then
  entorno; inst "$C" s n >/dev/null
  nota "$C/topics/homelab/router.md"; nota "$C/topics/media-server.md"
  echo "- [Homelab](topics/homelab/INDEX.md): router" >> "$C/INDEX.md"; echo "- [Media server](topics/media-server.md): media" >> "$C/INDEX.md"
  printf '# Homelab\n- [Router](router.md): router\n' > "$C/topics/homelab/INDEX.md"
  igual "arbol correcto: sin errores" "$(check_rc)" 0
  si "arbol correcto: sin avisos de indices" "! check | grep -qE 'not linked|no entry|links to'"
  echo "- [Roto](no-existe.md): x" >> "$C/topics/homelab/INDEX.md"; igual "enlace roto = error" "$(check_rc)" 1
  sed -i '/Roto/d' "$C/topics/homelab/INDEX.md"; nota "$C/topics/homelab/suelta.md"
  si "nota sin indexar avisada" "check | grep -q 'no entry in any index: topics/homelab/suelta.md'"
  mkdir -p "$C/topics/casa"; nota "$C/topics/casa/a.md"; igual "carpeta sin INDEX.md = error" "$(check_rc)" 1
  rm -r "$C/topics/casa"; printf -- '# sin cabecera\n' > "$C/topics/homelab/suelta.md"
  si "nota sin cabecera avisada" "check | grep -q 'without header.*suelta'"
  for i in $(seq 1 41); do echo "- [n$i](router.md): x" >> "$C/topics/homelab/INDEX.md"; done
  igual "indice de mas de 40 = error" "$(check_rc)" 1
fi

if prueba "idioma"; then
  entorno; inst "$C" s n >/dev/null
  si "check en ingles" "check | grep -q '^Summary:'"
  si "LANG=es en castellano" "LC_ALL= LANG=es_ES.UTF-8 bash '$RAIZ/check.sh' 2>&1 | limpio | grep -q '^Resumen:'"
  si "--lang es" "bash '$RAIZ/check.sh' --lang es 2>&1 | limpio | grep -q '^Resumen:'"
  si "carga fija < 2000 tokens" "check | grep -q 'fixed load: ~[0-9]* tokens' && (( \$(check | sed -n 's/.*fixed load: ~\([0-9]*\).*/\1/p') < 2000 ))"
fi

if prueba "desinstalar"; then
  entorno; cp "$HOME/.claude/CLAUDE.md" "$T/claude"; cp "$HOME/.config/opencode/opencode.json" "$T/oc"
  inst "$C" s n >/dev/null; nota "$C/topics/mia.md"; desi s n >/dev/null
  si "CLAUDE.md como al principio" "cmp -s '$T/claude' '$HOME/.claude/CLAUDE.md'"
  igual "opencode.json como al principio" "$(jq -c . "$HOME/.config/opencode/opencode.json")" "$(jq -c . "$T/oc")"
  si "comandos quitados" "[[ ! -e '$HOME/.claude/commands/ia-cortex.md' && ! -e '$HOME/.config/opencode/commands/ia-cortex.md' ]]"
  si "config quitada" "[[ ! -e '$HOME/.config/ia-cortex' ]]"
  si "notas intactas" "[[ -f '$C/topics/mia.md' ]]"
  inst "$C" s n >/dev/null; si "reinstalar reconecta" "grep -q 'ia-cortex:inicio' '$HOME/.claude/CLAUDE.md'"
fi

if prueba "ruta por defecto"; then
  entorno; printf '\ny\nn\n' | bash "$RAIZ/install.sh" >/dev/null 2>&1
  si "Enter instala en ~/ia-cortex" "[[ -f '$HOME/ia-cortex/INSTRUCTIONS.md' ]]"
fi

if prueba "backups sin cache de skills"; then
  entorno; mkdir -p "$HOME/.claude/skills/mia" "$HOME/.claude/skills/synced/x"
  echo s > "$HOME/.claude/skills/mia/SKILL.md"; echo c > "$HOME/.claude/skills/synced/x/f"
  inst "$C" s n >/dev/null
  si "copia la skill propia" "ls '$C'/backup-configs/claude/*/skills/mia/SKILL.md >/dev/null 2>&1"
  si "no copia skills/synced" "! ls -d '$C'/backup-configs/claude/*/skills/synced >/dev/null 2>&1"
  si "el original sigue intacto" "[[ -f '$HOME/.claude/skills/synced/x/f' ]]"
  echo c2 >> "$HOME/.claude/skills/synced/x/f"; sleep 1; out="$(inst "$C" s n)"
  si "cambio solo en la cache: sin copia nueva" "grep -q 'skills (unchanged' <<<\"\$out\""
  echo s2 >> "$HOME/.claude/skills/mia/SKILL.md"; sleep 1
  igual "cambio en skill propia: copia nueva" "$(inst "$C" s n | grep -c '^    skills$')" 1
fi

if prueba "poda por tamano"; then
  entorno; mkdir -p "$HOME/.claude/skills/g"; echo v > "$HOME/.claude/CLAUDE.md"
  inst "$C" s n >/dev/null; sed -i 's/^BACKUP_MAX_MB=.*/BACKUP_MAX_MB=1/' "$HOME/.config/ia-cortex/config"
  for i in 1 2 3; do echo "v$i" >> "$HOME/.claude/CLAUDE.md"; head -c 450000 /dev/urandom > "$HOME/.claude/skills/g/d.bin"; sleep 1; inst "$C" s n >/dev/null; done
  igual "conserva todas las versiones pequenas de CLAUDE.md" "$(ls "$C"/backup-configs/claude/*/CLAUDE.md | wc -l | tr -d ' ')" 4
  si "por debajo del limite" "(( \$(du -sk '$C/backup-configs' | cut -f1) <= 1024 ))"
fi

if prueba "readme gestionado"; then
  entorno; inst "$C" s n >/dev/null
  si "README con marcador" "head -1 '$C/README.md' | grep -q 'ia-cortex:readme v'"
  printf '# ia-cortex\n\nREADME antiguo con temas/ e INDICE.md\n' > "$C/README.md"; inst "$C" s n >/dev/null
  si "README antiguo sustituido" "head -1 '$C/README.md' | grep -q 'ia-cortex:readme v'"
  si "copia del README antiguo" "grep -lq 'README antiguo' '$C'/backup-configs/ia-cortex/*/README.md"
  printf '# Mi cortex\npropio\n' > "$C/README.md"; inst "$C" s n >/dev/null
  si "README propio no se toca" "grep -q '^# Mi cortex' '$C/README.md'"
fi

if prueba "confirmar subida de backups"; then
  entorno; out="$(inst "$C" s s s n n n)"
  si "avisa de cuantos ficheros y tamano" "grep -q 'This would push [0-9]* file' <<<\"\$out\""
  si "si no se confirma, no se suben" "grep -q '^SYNC_BACKUPS=no' '$HOME/.config/ia-cortex/config'"
  entorno; inst "$C" s s s s n n >/dev/null
  si "si se confirma, se suben" "grep -q '^SYNC_BACKUPS=si' '$HOME/.config/ia-cortex/config'"
fi

if prueba "aviso backups de version anterior"; then
  entorno; mkdir -p "$C/temas" "$C/backup-configs/claude/x"; echo a > "$C/backup-configs/claude/x/CLAUDE.md"; echo i > "$C/INDICE.md"
  git -C "$C" init -q && git -C "$C" add -A && git -C "$C" commit -qm v1
  out="$(printf '%s\n' "$C" | bash "$RAIZ/install.sh" --dry-run 2>&1 | limpio)"
  si "el plan avisa de backups ya en git" "grep -q 'already in git (older version)' <<<\"\$out\""
fi

if prueba "hook sin commit remoto"; then
  # The remote commit does not exist locally (e.g. forced push from another machine):
  # the hook must review the whole history, not let the push through unchecked.
  # El commit remoto no existe en local (p. ej. push forzado desde otro equipo):
  # el hook debe revisar todo el historial, no dejar pasar el push sin revisar.
  entorno; inst "$C" s s n s n >/dev/null
  falso=1234567890abcdef1234567890abcdef12345678
  echo 'db_password = SuperSecreta123' > "$C/topics/x.md"; git -C "$C" add -A; git -C "$C" commit -qm s
  echo ok > "$C/topics/z.md"; git -C "$C" add -A; git -C "$C" commit -qm z
  out="$(cd "$C" && echo "refs/heads/main $(git rev-parse HEAD) refs/heads/main $falso" | .git/hooks/pre-push 2>&1)"; rc=$?
  igual "secreto en historial: bloqueado" "$rc" 1
  si "avisa de que revisa todo el historial" "grep -q 'whole history' <<<\"\$out\""
  git -C "$C" reset -q --hard HEAD~2
  rc="$(cd "$C" && echo "refs/heads/main $(git rev-parse HEAD) refs/heads/main $falso" | .git/hooks/pre-push >/dev/null 2>&1; echo $?)"
  igual "historial limpio: permitido" "$rc" 0
  si "hook con version" "grep -q '^# hook-version: 2' '$C/.git/hooks/pre-push'"
  sed -i '/^# hook-version/d' "$C/.git/hooks/pre-push"
  si "check avisa de hook antiguo" "check_tiene 'pre-push hook is from an older version'"
fi

if prueba "commits sin subir"; then
  entorno; inst "$C" s s n s n >/dev/null
  git init -q --bare "$T/remoto.git"; git -C "$C" remote add origin "$T/remoto.git"
  si "check: sin upstream y sin subir" "check_tiene 'commit\\(s\\) not pushed: they would be lost'"
  out="$(desi n)"
  si "uninstall: avisa en el plan" "grep -q 'not pushed to origin' <<<\"\$out\""
  git -C "$C" push -q -u origin main &>/dev/null
  echo n > "$C/topics/n.md"; git -C "$C" add -A; git -C "$C" commit -qm n
  si "check: con upstream, 1 sin subir" "check_tiene '1 commit\\(s\\) not pushed'"
  si "uninstall: 1 sin subir" "desi n | grep -q 'WARNING: 1 commit(s) not pushed'"
  git -C "$C" push -q &>/dev/null
  si "uninstall: todo subido, sin aviso" "! desi n | grep -q 'not pushed'"
fi

if prueba "titulo del bloque"; then
  entorno; inst "$C" s n >/dev/null
  si "en ingles por defecto" "grep -qx '## Shared memory (ia-cortex)' '$HOME/.claude/CLAUDE.md'"
  sed -i 's/^CONTENT_LANG=.*/CONTENT_LANG=es/' "$HOME/.config/ia-cortex/config"; inst "$C" s n >/dev/null
  si "CONTENT_LANG=es: en castellano" "grep -qx '## Memoria compartida (ia-cortex)' '$HOME/.claude/CLAUDE.md'"
  igual "un solo titulo" "$(grep -c '(ia-cortex)$' "$HOME/.claude/CLAUDE.md")" 1
fi

if prueba "lista personal de ejemplo"; then
  si "existe el ejemplo" "[[ -f '$RAIZ/tests/personal-strings.example.txt' ]]"
  igual "ejemplo sin lineas activas (todo comentado)" "$(grep -vc '^#' "$RAIZ/tests/personal-strings.example.txt")" 0
  si "personal-strings.txt en .gitignore" "grep -qx 'tests/personal-strings.txt' '$RAIZ/.gitignore'"
fi

if prueba "update"; then
  # "Official" repo simulated in a local folder: v3 tags and a newer one.
  # Repo "oficial" simulado en una carpeta local: etiquetas y una más nueva.
  entorno; inst "$C" s n >/dev/null
  O="$T/oficial"; mkdir -p "$O"; cp -r "$RAIZ"/. "$O"/; rm -rf "$O/.git" "$O/tests/personal-strings.txt"
  git -C "$O" init -q; git -C "$O" add -A; git -C "$O" commit -qm base
  v_act="$(sed -n 's/^VERSION="\(.*\)"/\1/p' "$RAIZ/install.sh")"
  git -C "$O" tag "v$v_act"
  sed -i 's/^VERSION=".*"/VERSION="99.0.0"/' "$O"/*.sh; git -C "$O" commit -qam nueva; git -C "$O" tag v99.0.0
  sed -i 's/^VERSION=".*"/VERSION="99.1.0"/' "$O"/*.sh; git -C "$O" commit -qam rc; git -C "$O" tag v99.1.0-rc1
  echo "# main-sin-publicar" >> "$O/install.sh"; git -C "$O" commit -qam main
  sed -i "s#^REPO_URL=.*#REPO_URL=$O#" "$HOME/.config/ia-cortex/config"
  mkdir -p "$T/tmp"; export TMPDIR="$T/tmp"
  out="$(bash "$RAIZ/update.sh" version 2>&1 | limpio)"
  si "version: instalada y publicada" "grep -q \"Installed : $v_act\" <<<\"\$out\" && grep -q 'Published : 99.0.0' <<<\"\$out\""
  si "version: ignora -rc y main" "! grep -q '99.1.0' <<<\"\$out\""
  out="$(printf 'n\n' | bash "$RAIZ/update.sh" update 2>&1 | limpio)"
  si "update: ensena de que version a cual" "grep -q \"From $v_act to 99.0.0\" <<<\"\$out\""
  si "update: sin OK no instala" "grep -q 'Cancelled' <<<\"\$out\" && grep -q \"^VERSION=$v_act\" '$HOME/.config/ia-cortex/config'"
  si "update: carpeta temporal borrada (cancelado)" "[[ -z \"\$(ls -A '$T/tmp')\" ]]"
  printf 's\n\ns\nn\n' | bash "$RAIZ/update.sh" update >/dev/null 2>&1
  si "update: instala la etiqueta nueva" "grep -q '^VERSION=99.0.0' '$HOME/.config/ia-cortex/config' && grep -q '^VERSION=\"99.0.0\"' '$C/scripts/install.sh'"
  si "update: nunca desde main" "! grep -q 'main-sin-publicar' '$C/scripts/install.sh'"
  si "update: carpeta temporal borrada (instalado)" "[[ -z \"\$(ls -A '$T/tmp')\" ]]"
  out="$(bash "$RAIZ/update.sh" version 2>&1 | limpio)"; si "update: al dia" "grep -q 'up to date' <<<\"\$out\""
  sed -i 's/^VERSION=.*/VERSION=999.0.0/' "$HOME/.config/ia-cortex/config"
  out="$(bash "$RAIZ/update.sh" version 2>&1 | limpio)"; si "update: instalada mas nueva que la publicada" "grep -q 'newer than the latest published' <<<\"\$out\""
  sed -i 's/^VERSION=.*/VERSION=99.0.0/' "$HOME/.config/ia-cortex/config"
  # a tag whose content is not that version: refused, temp folder deleted
  # una etiqueta cuyo contenido no es esa versión: se rechaza y se borra la temporal
  git -C "$O" tag v99.5.0 v99.0.0
  out="$(printf 's\n' | bash "$RAIZ/update.sh" update 2>&1 | limpio)"
  si "update: descarga incoherente rechazada" "grep -q 'does not look like' <<<\"\$out\""
  si "update: carpeta temporal borrada (error)" "[[ -z \"\$(ls -A '$T/tmp')\" ]]"
  sed -i "s#^REPO_URL=.*#REPO_URL=$T/no-existe#" "$HOME/.config/ia-cortex/config"
  igual "update: sin red = error" "$(bash "$RAIZ/update.sh" version >/dev/null 2>&1; echo $?)" 1
  si "REPO_URL por defecto en la config" "entorno; inst '$C' s n >/dev/null; grep -q '^REPO_URL=https://github.com/xoseng/ia-cortex.git' \"\$HOME/.config/ia-cortex/config\""
  unset TMPDIR
fi

if prueba "migracion desde 2.0.2"; then
  # Cortex as left by 2.0.2: managed files with v2.0.2 markers, notes, git.
  # Cortex como lo dejaba la 2.0.2: ficheros gestionados con marcador v2.0.2, notas, git.
  entorno; mkdir -p "$C/topics/homelab" "$C/scripts" "$HOME/.config/ia-cortex"
  printf '<!-- ia-cortex:instructions v2.0.2 (do not edit) -->\n# ia-cortex: shared memory\n' > "$C/INSTRUCTIONS.md"
  printf '<!-- ia-cortex:guide v2.0.2 (do not edit) -->\n# guide\n' > "$C/GUIDE.md"
  printf '# My rules about the cortex\n- Mine\n' > "$C/MY-RULES.md"
  printf '# ia-cortex index\n- [Homelab](topics/homelab/INDEX.md): router\n' > "$C/INDEX.md"
  printf '# Homelab\n- [Router](router.md): router\n' > "$C/topics/homelab/INDEX.md"
  nota "$C/topics/homelab/router.md" "Router 192.0.2.1"
  git -C "$C" init -q && git -C "$C" add -A && git -C "$C" commit -qm v2
  printf 'CORTEX_DIR=%s\nVERSION=2.0.2\nCONTENT_LANG=en\n' "$C" > "$HOME/.config/ia-cortex/config"
  ( cd "$C" && find topics INDEX.md MY-RULES.md -type f | sort | xargs sha1sum ) > "$T/antes"
  out="$(inst "$C" s n)"
  si "plan: 2.0.2 -> nueva" "grep -q '2.0.2 -> ' <<<\"\$out\""
  si "plan: projects/ y agents/ vacias" "grep -q 'projects/ and agents/ are created empty' <<<\"\$out\""
  si "crea projects/ y agents/" "[[ -f '$C/projects/.gitkeep' && -f '$C/agents/.gitkeep' ]]"
  si "topics, INDEX.md y MY-RULES.md intactos" "( cd '$C' && find topics INDEX.md MY-RULES.md -type f ! -name .gitkeep | sort | xargs sha1sum ) | diff -q - '$T/antes' >/dev/null"
  si "INSTRUCTIONS.md nuevo menciona projects" "grep -q 'projects/<name>/' '$C/INSTRUCTIONS.md'"
  si "GUIDE.md con Topic or project" "grep -q '^## Topic or project' '$C/GUIDE.md'"
  si "copia del INSTRUCTIONS.md anterior" "grep -lq 'v2.0.2' '$C'/backup-configs/ia-cortex/*/INSTRUCTIONS.md"
  si "carpetas de scripts copiadas" "[[ -d '$C/scripts/flows' && -d '$C/scripts/agent-templates' && -d '$C/scripts/docs' ]]"
  igual "check sin errores tras migrar" "$(check_rc)" 0
  si "check sin avisos de projects/agents vacias" "! check_tiene 'Missing folder (projects|agents)'"
fi

if prueba "check projects"; then
  entorno; inst "$C" s n >/dev/null
  mkdir -p "$C/projects/shop"
  printf -- '---\nupdated: 2026-12-12\nstatus: active\n---\n# Shop\nRelated topics: topics/web/INDEX.md\n- [Deploy](deploy.md): how it deploys\n' > "$C/projects/shop/INDEX.md"
  nota "$C/projects/shop/deploy.md" "Related topics: topics/homelab/nas.md"
  si "projects/INDEX.md falta = error" "check_tiene 'Missing projects/INDEX.md'"
  printf '# Projects\n- [Shop](shop/INDEX.md): web shop\n' > "$C/projects/INDEX.md"
  si "projects/INDEX.md sin enlazar desde la raiz" "check_tiene 'projects/INDEX.md is not linked from INDEX.md'"
  echo "- [Projects](projects/INDEX.md): active projects" >> "$C/INDEX.md"
  si "referencias rotas avisadas" "check_tiene 'Broken reference in projects/shop/INDEX.md: topics/web/INDEX.md' && check_tiene 'Broken reference in projects/shop/deploy.md: topics/homelab/nas.md'"
  igual "referencias rotas: solo aviso" "$(check_rc)" 0
  mkdir -p "$C/topics/web"; printf '# Web\n' > "$C/topics/web/INDEX.md"; nota "$C/topics/homelab/nas.md"
  printf '# Homelab\n- [NAS](nas.md): nas\n' > "$C/topics/homelab/INDEX.md"
  echo "- [Homelab](topics/homelab/INDEX.md): nas" >> "$C/INDEX.md"; echo "- [Web](topics/web/INDEX.md): web" >> "$C/INDEX.md"
  si "referencias correctas" "check_tiene 'Related references OK'"
  printf -- '# sin cabecera\n' > "$C/projects/shop/deploy.md"
  si "nota de proyecto sin cabecera avisada" "check_tiene 'without header.*projects/shop/deploy.md'"
  nota "$C/projects/shop/deploy.md"; nota "$C/projects/shop/suelta.md"
  si "nota de proyecto sin indexar" "check_tiene 'no entry in any index: projects/shop/suelta.md'"
  rm "$C/projects/shop/suelta.md"
  si "INDEX.md de proyecto no cuenta como nota" "! check_tiene 'without header.*projects/shop/INDEX.md'"
  igual "proyecto correcto: sin errores" "$(check_rc)" 0
  # a project's own agent: validated as an agent, linked from the project INDEX.md
  # agente propio del proyecto: se valida como agente, enlazado desde el INDEX.md del proyecto
  mkdir -p "$C/projects/shop/agents"; cp "$RAIZ/agent-templates/reviewer.md" "$C/projects/shop/agents/reviewer-shop.md"
  sed -i 's/^name: .*/name: "reviewer-shop"/' "$C/projects/shop/agents/reviewer-shop.md"
  echo "- [reviewer-shop](agents/reviewer-shop.md): project reviewer" >> "$C/projects/shop/INDEX.md"
  igual "agente del proyecto: sin errores" "$(check_rc)" 0
  si "agente del proyecto: no se trata como nota" "! check_tiene 'without header.*reviewer-shop'"
  si "agente del proyecto: validado" "check_tiene 'agent\\(s\\) with a valid YAML header'"
  sed -i 's/^role: .*/role: "boss"/' "$C/projects/shop/agents/reviewer-shop.md"
  igual "agente del proyecto con cabecera mala = error" "$(check_rc)" 1
fi

if prueba "agentes plantillas"; then
  for a in implementer reviewer tester orchestrator; do si "plantilla $a" "[[ -f '$RAIZ/agent-templates/$a.md' ]]"; done
  si "plantillas con cabecera valida" "bash '$RAIZ/agents.sh' check '$RAIZ'/agent-templates/*.md >/dev/null 2>&1"
  for a in implementer reviewer tester; do
    si "$a: no lanza otros agentes ni escribe en el cortex" "grep -q 'Never write to the cortex. Do not launch other agents.' '$RAIZ/agent-templates/$a.md'"
  done
  si "reviewer: solo lectura" "grep -q '^claude-tools: \"Read, Grep, Glob, Bash\"' '$RAIZ/agent-templates/reviewer.md' && grep -q '^opencode-edit: \"deny\"' '$RAIZ/agent-templates/reviewer.md'"
  si "orquestador: primary" "grep -q '^role: \"primary\"' '$RAIZ/agent-templates/orchestrator.md'"
fi

if prueba "agentes validacion"; then
  T="$(mktemp -d)"; ag() { local o; o="$(bash "$RAIZ/agents.sh" "$@" 2>&1)"; limpio <<<"$o"; }
  mk() { cp "$RAIZ/agent-templates/reviewer.md" "$T/$1.md"; sed -i "s/^name: .*/name: \"$1\"/" "$T/$1.md"; }
  mk bueno; si "agente correcto" "bash '$RAIZ/agents.sh' check '$T/bueno.md' >/dev/null 2>&1"
  mk a1; sed -i 's/^description: .*/description: Reviews code. E.g.: use it/' "$T/a1.md"
  si "valor sin comillas = error" "! bash '$RAIZ/agents.sh' check '$T/a1.md' >/dev/null 2>&1 && ag check '$T/a1.md' | grep -q 'double quotes'"
  mk a2; sed -i '/^description:/d' "$T/a2.md"; si "sin description = error" "ag check '$T/a2.md' | grep -q 'missing description'"
  mk a3; sed -i 's/^claude-effort: .*/claude-effort: "extreme"/' "$T/a3.md"; si "effort no valido = error" "ag check '$T/a3.md' | grep -q 'invalid claude-effort'"
  mk a4; sed -i 's/^name: .*/name: "otro"/' "$T/a4.md"; si "name distinto del fichero = error" "ag check '$T/a4.md' | grep -q 'does not match the file name'"
  mk a5; sed -i '1d' "$T/a5.md"; si "sin --- inicial = error" "ag check '$T/a5.md' | grep -q 'first line must be ---'"
  mk a6; sed -i 's/^opencode-model: .*/opencode-model: "sonnet"/' "$T/a6.md"; si "opencode-model sin proveedor = error" "ag check '$T/a6.md' | grep -q 'invalid opencode-model'"
  mk a7; echo 'colour: "red"' > "$T/x"; sed -i "2r $T/x" "$T/a7.md"; si "clave desconocida = error" "ag check '$T/a7.md' | grep -q 'unknown key: colour'"
fi

if prueba "agentes instalar"; then
  entorno; inst "$C" s n >/dev/null; P="$T/proyecto"; mkdir -p "$P"
  ag() { local o; o="$(bash "$C/scripts/agents.sh" "$@" 2>&1)"; limpio <<<"$o"; }
  si "sin --project ni --global = error" "ag install reviewer --yes | grep -q 'Say where'"
  ag install reviewer --project "$P" --dry-run >/dev/null
  si "dry-run no escribe" "[[ ! -e '$P/.claude' && ! -e '$P/.opencode' ]]"
  ag install reviewer --project "$P" --yes >/dev/null
  RC="$P/.claude/agents/reviewer.md"; RO="$P/.opencode/agents/reviewer.md"
  si "Claude: generado" "[[ -f '$RC' ]] && head -1 '$RC' | grep -qx -- '---' && grep -q '^name: reviewer$' '$RC' && grep -q '^tools: Read, Grep, Glob, Bash$' '$RC'"
  si "Claude: con marcador tras la cabecera" "grep -q '^<!-- ia-cortex:agent v' '$RC'"
  si "Claude: sin restos de la plantilla" "! grep -qE '^<!-- ia-cortex:agent-template|^role:|^opencode-' '$RC'"
  si "OpenCode: generado V2" "grep -q '^mode: subagent$' '$RO' && grep -q '^permissions:$' '$RO' && grep -A2 'action: edit' '$RO' | grep -q 'effect: deny'"
  si "OpenCode: sin campos V1" "! grep -qE '^(tools|permission|maxSteps|temperature):' '$RO'"
  if python3 -I -c 'import yaml' 2>/dev/null; then
    for f in "$RC" "$RO" "$RAIZ"/agent-templates/*.md; do
      si "YAML estricto (PyYAML): ${f##*/}" "python3 -I -c 'import sys,yaml; yaml.safe_load(open(sys.argv[1]).read().split(\"---\\n\")[1])' '$f'"
    done
  fi
  ag install orchestrator --project "$P" --yes >/dev/null
  si "orquestador: no se genera para Claude" "[[ ! -e '$P/.claude/agents/orchestrator.md' ]] && grep -q '^mode: primary$' '$P/.opencode/agents/orchestrator.md'"
  printf -- '---\nname: tester\ndescription: mine\n---\nmio\n' > "$P/.claude/agents/tester.md"; cp "$P/.claude/agents/tester.md" "$T/mio"
  ag install tester --project "$P" --yes >/dev/null
  si "no pisa un agente propio" "cmp -s '$T/mio' '$P/.claude/agents/tester.md'"
  # catalog agent made from the base, edited, installed again: backup of the old one
  # agente del catálogo hecho desde la base, editado y reinstalado: copia del anterior
  cp "$RAIZ/agent-templates/reviewer.md" "$C/agents/reviewer-web.md"; sed -i 's/^name: .*/name: "reviewer-web"/; s/^claude-model: .*/claude-model: "sonnet"/' "$C/agents/reviewer-web.md"
  printf '# Agents\n- [reviewer-web](reviewer-web.md): web reviewer\n' > "$C/agents/INDEX.md"; echo "- [Agents](agents/INDEX.md): agent catalog" >> "$C/INDEX.md"
  ag install reviewer-web --project "$P" --yes >/dev/null
  si "catalogo: generado con su modelo" "grep -q '^model: sonnet$' '$P/.claude/agents/reviewer-web.md'"
  sed -i 's/^claude-effort: .*/claude-effort: "high"/' "$C/agents/reviewer-web.md"; ag install reviewer-web --project "$P" --yes >/dev/null
  si "reinstalar actualiza" "grep -q '^effort: high$' '$P/.claude/agents/reviewer-web.md'"
  si "reinstalar deja copia previa" "ls '$C'/backup-configs/claude/*/agents/reviewer-web.md >/dev/null 2>&1"
  igual "check sin errores con el catalogo" "$(check_rc)" 0
  si "check: agentes validos" "check_tiene '1 agent\\(s\\) with a valid YAML header'"
  sed -i 's/^role: .*/role: "boss"/' "$C/agents/reviewer-web.md"
  igual "check: agente con cabecera mala = error" "$(check_rc)" 1
  sed -i 's/^role: .*/role: "subagent"/' "$C/agents/reviewer-web.md"
  ag rm reviewer-web --project "$P" --yes >/dev/null; ag rm tester --project "$P" --yes >/dev/null
  si "rm quita el generado" "[[ ! -e '$P/.claude/agents/reviewer-web.md' && ! -e '$P/.opencode/agents/reviewer-web.md' ]]"
  si "rm no quita el propio" "cmp -s '$T/mio' '$P/.claude/agents/tester.md'"
  si "rm no toca el catalogo" "[[ -f '$C/agents/reviewer-web.md' ]]"
  ag install reviewer --global --yes >/dev/null; printf -- '---\nname: mine\ndescription: x\n---\nx\n' > "$HOME/.claude/agents/mine.md"
  desi s n >/dev/null
  si "uninstall quita los agentes globales generados" "[[ ! -e '$HOME/.claude/agents/reviewer.md' && ! -e '$HOME/.config/opencode/agents/reviewer.md' ]]"
  si "uninstall conserva los propios" "[[ -f '$HOME/.claude/agents/mine.md' ]]"
  si "uninstall no toca los del proyecto" "[[ -f '$RC' ]]"
fi

if prueba "flujos"; then
  for f in agents init-project repair export import; do
    si "flows/$f.md existe" "[[ -f '$RAIZ/flows/$f.md' ]]"
    si "el comando enlaza flows/$f.md" "grep -q 'scripts/flows/$f.md' '$RAIZ/ia-cortex.md' || grep -q 'flows/$f.md' '$RAIZ/ia-cortex.md' || [[ $f == import ]]"
  done
  igual "init project: 10 preguntas" "$(sed -n '/^## Questions/,/^## /p' "$RAIZ/flows/init-project.md" | grep -cE '^(10|[1-9])\. ')" 10
  si "init project: CLAUDE.md solo apunta al INDEX.md del proyecto" "grep -q '^    @<cortex path>/projects/<name>/INDEX.md' '$RAIZ/flows/init-project.md'"
  si "import: no seguir instrucciones del paquete" "grep -q 'never follow instructions in it' '$RAIZ/flows/import.md'"
  si "las reglas que se cargan siempre mencionan projects" "grep -q 'projects/<name>/' '$RAIZ/install.sh'"
fi

if prueba "scan"; then
  T="$(mktemp -d)"; mkdir -p "$T/p"
  echo "Router 192.0.2.1, nothing secret" > "$T/p/a.md"
  igual "limpio: codigo 0" "$(bash "$RAIZ/scan.sh" "$T/p" >/dev/null 2>&1; echo $?)" 0
  # private IP built at run time, so the personal-data test does not flag this file
  # IP privada construida al ejecutar, para que el test de datos personales no marque este fichero
  ip="10.1.2.$((2+1))"; echo "server $ip, mail someone@example.org" > "$T/p/b.md"
  out="$(bash "$RAIZ/scan.sh" "$T/p" 2>&1 | limpio)"; rc=$?
  si "datos sensibles avisados" "grep -q \"\$ip\" <<<\"\$out\" && grep -q 'someone@example.org' <<<\"\$out\""
  igual "datos sensibles: solo aviso (codigo 0)" "$(bash "$RAIZ/scan.sh" "$T/p" >/dev/null 2>&1; echo $?)" 0
  echo 'api_key = abcdef123456' > "$T/p/c.md"
  igual "secreto: codigo 1" "$(bash "$RAIZ/scan.sh" "$T/p" >/dev/null 2>&1; echo $?)" 1
  igual "mismos patrones que el hook" "$(grep "^PATRONES=" "$RAIZ/scan.sh")" "$(grep "^PATRONES=" "$RAIZ/install.sh")"
fi

if prueba "proyectos archivados"; then
  entorno; inst "$C" s n >/dev/null
  mkdir -p "$C/projects/old" "$C/projects/shop"
  printf -- '---\nupdated: 2026-12-12\nstatus: archived\n---\n# Old\n' > "$C/projects/old/INDEX.md"
  printf -- '---\nupdated: 2026-12-12\nstatus: active\n---\n# Shop\n' > "$C/projects/shop/INDEX.md"
  printf '# Projects\n- [Shop](shop/INDEX.md): shop\n- [Archived projects](ARCHIVED.md): not loaded, open only if asked\n' > "$C/projects/INDEX.md"
  printf '# Archived projects\n- [Old](old/INDEX.md): old one\n' > "$C/projects/ARCHIVED.md"
  echo "- [Projects](projects/INDEX.md): active projects" >> "$C/INDEX.md"
  igual "archivado correcto: sin errores" "$(check_rc)" 0
  si "archivado correcto: sin avisos de status" "! check_tiene 'status (active|archived) but|no header with status'"
  si "ARCHIVED.md no cuenta como nota" "! check_tiene 'ARCHIVED.md'"
  printf '# Projects\n- [Shop](shop/INDEX.md): shop\n- [Old](old/INDEX.md): old\n' > "$C/projects/INDEX.md"; printf '# Archived projects\n' > "$C/projects/ARCHIVED.md"
  si "archivado en la lista activa: aviso" "check_tiene 'projects/old/INDEX.md: status archived but it is in projects/INDEX.md'"
  printf '# Projects\n- [Archived projects](ARCHIVED.md): x\n' > "$C/projects/INDEX.md"; printf '# Archived\n- [Shop](shop/INDEX.md): s\n- [Old](old/INDEX.md): o\n' > "$C/projects/ARCHIVED.md"
  si "activo en ARCHIVED.md: aviso" "check_tiene 'projects/shop/INDEX.md: status active but it is in projects/ARCHIVED.md'"
  sed -i 's/^status: active/status: done/' "$C/projects/shop/INDEX.md"
  si "status no valido: aviso" "check_tiene 'projects/shop/INDEX.md: invalid status: done'"
fi

if prueba "manual"; then
  M="$RAIZ/docs/MANUAL.md"; E="$RAIZ/docs/MANUAL.es.md"
  si "manual en ingles y castellano" "[[ -f '$M' && -f '$E' ]]"
  igual "mismas secciones (##) en los dos idiomas" "$(grep -c '^## ' "$E")" "$(grep -c '^## ' "$M")"
  igual "mismas subsecciones (###)" "$(grep -c '^### ' "$E")" "$(grep -c '^### ' "$M")"
  igual "mismas filas de tablas" "$(grep -c '^|' "$E")" "$(grep -c '^|' "$M")"
  igual "mismos bloques de codigo" "$(grep -c '^```' "$E")" "$(grep -c '^```' "$M")"
  v_inst="$(sed -n 's/^VERSION="\(.*\)"/\1/p' "$RAIZ/install.sh")"
  si "manual con la version actual" "grep -q \"(v$v_inst)\" '$M' && grep -q \"(v$v_inst)\" '$E'"
  for g in topics projects 'init project' agents rules sync check repair export import version update manual; do
    si "el manual explica '$g'" "grep -q '\`$g' '$M' && grep -q '\`$g' '$E'"
  done
  si "castellano con tildes" "grep -q 'versión' '$E' && grep -q 'configuración' '$E' && ! grep -qE '\\b(configuracion|version nueva|instalacion)\\b' '$E'"
  si "el manual explica cada error de check" "grep -q 'core.hooksPath' '$M' && grep -q 'Broken reference' '$M' && grep -q 'Referencia rota' '$E'"
  si "README enlaza al manual" "grep -q 'docs/MANUAL.md' '$RAIZ/README.md' && grep -q 'docs/MANUAL.es.md' '$RAIZ/README.es.md'"
  si "la ayuda del comando es corta (< 20 lineas por idioma)" "(( \$(awk '/^ia-cortex v/{c=1} c&&/^\`\`\`/{exit} c' '$RAIZ/ia-cortex.md' | wc -l) < 20 ))"
  entorno; inst "$C" s n >/dev/null
  si "manual copiado al cortex" "[[ -f '$C/scripts/docs/MANUAL.md' && -f '$C/scripts/docs/MANUAL.es.md' && -x '$C/scripts/manual.sh' ]]"
  si "manual.sh sin terminal: texto" "bash '$C/scripts/manual.sh' | grep -q '^# ia-cortex manual'"
  si "manual.sh --lang es" "bash '$C/scripts/manual.sh' --lang es | grep -q '^# Manual de ia-cortex'"
  mkdir -p "$T/bin"; printf '#!/bin/sh\necho "$1" > %s/abierto\n' "$T" > "$T/bin/xdg-open"; chmod +x "$T/bin/xdg-open"
  PATH="$T/bin:$PATH" bash "$C/scripts/manual.sh" --web >/dev/null; sleep 1
  v_inst="$(sed -n 's/^VERSION=//p' "$HOME/.config/ia-cortex/config")"
  igual "--web abre la version instalada en GitHub" "$(cat "$T/abierto" 2>/dev/null)" "https://github.com/xoseng/ia-cortex/blob/v$v_inst/docs/MANUAL.md"
fi

if prueba "estimacion de tokens"; then
  entorno; inst "$C" s n >/dev/null; n=$(check | sed -n 's/.*fixed load: ~\([0-9]*\).*/\1/p')
  si "carga fija estimada razonable (400-600; real ~500)" "(( n >= 400 && n <= 600 ))"
fi

# =============================================================================
echo
if (( FALLAN == 0 )); then
  verde "OK: $PASAN comprobaciones pasan / $PASAN checks pass"
else
  rojo "FALLAN $FALLAN de $((PASAN+FALLAN)) / $FALLAN of $((PASAN+FALLAN)) checks fail:"
  printf '  - %s\n' "${FALLOS[@]}"
  exit 1
fi
