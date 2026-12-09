#!/usr/bin/env bash
# =============================================================================
#  tests/run.sh: pruebas automaticas de ia-cortex / automated tests
#
#  Cada prueba usa un HOME temporal (mktemp -d): NUNCA toca tu configuracion
#  real. Each test uses a temporary HOME: your real config is never touched.
#
#  Uso / usage:  tests/run.sh            (todas / all)
#                tests/run.sh sync       (solo las que contienen "sync")
#  Requisitos: bash, git, jq. Sale con codigo 1 si falla alguna prueba.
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
# instalar respondiendo con las lineas dadas (ruta incluida)
inst()  { printf '%s\n' "$@" | bash "$RAIZ/install.sh" 2>&1 | limpio; }
desi()  { printf '%s\n' "$@" | bash "$RAIZ/uninstall.sh" 2>&1 | limpio; }
check() { bash "$RAIZ/check.sh" "$@" 2>&1 | limpio; }
check_rc() { bash "$RAIZ/check.sh" "$@" >/dev/null 2>&1; echo $?; }
nota()  { mkdir -p "$(dirname "$1")"; printf -- '---\nupdated: 2026-12-07\nstatus: verified\n---\n%s\n' "${2:-x}" > "$1"; }

prueba() { PRUEBA="$1"; [[ -z $FILTRO || $1 == *"$FILTRO"* ]] || return 1; echo "• $1"; return 0; }

# =============================================================================
if prueba "versiones"; then
  v_inst="$(sed -n 's/^VERSION="\(.*\)"/\1/p' "$RAIZ/install.sh")"
  for f in uninstall.sh check.sh sync.sh; do
    igual "VERSION de $f" "$(sed -n 's/^VERSION="\(.*\)"/\1/p' "$RAIZ/$f")" "$v_inst"
  done
  igual "version de ia-cortex.md" "$(sed -n 's/.*ia-cortex:comando v\([0-9.]*\).*/\1/p' "$RAIZ/ia-cortex.md")" "$v_inst"
  si "la ayuda del comando muestra la misma version" "grep -q \"ia-cortex v$v_inst \" '$RAIZ/ia-cortex.md'"
  igual "ayuda en los dos idiomas con esa version" "$(grep -c "^ia-cortex v$v_inst " "$RAIZ/ia-cortex.md")" 2
  for f in install.sh uninstall.sh check.sh sync.sh tests/run.sh; do
    si "$f es ejecutable (./$f)" "[[ -x '$RAIZ/$f' ]]"
  done
fi

if prueba "cabecera yaml del comando"; then
  # Cabecera entre los dos primeros "---". Un valor sin comillas no puede llevar
  # ": " (YAML lo toma como otra clave y OpenCode/GitHub fallan al leerlo).
  cab="$(awk 'NR==1 && $0=="---"{c=1; next} c && $0=="---"{exit} c' "$RAIZ/ia-cortex.md")"
  si "ia-cortex.md tiene cabecera con description" "grep -q '^description:' <<<\"\$cab\""
  malas="$(grep -E '^[A-Za-z_-]+: [^\"'"'"'].*: ' <<<"$cab" || true)"
  igual "valores con ': ' van entre comillas" "$malas" ""
fi

if prueba "datos personales"; then
  # Ficheros publicados del repo (sin .git ni la lista local de palabras)
  mapfile -t PUB < <(find "$RAIZ" -type f ! -path '*/.git/*' ! -name personal-strings.txt ! -name LICENSE | sort)
  ips="$(grep -noE '\b(192\.168|10\.[0-9]{1,3}|172\.(1[6-9]|2[0-9]|3[01]))\.[0-9]{1,3}\.[0-9]{1,3}\b' "${PUB[@]}" || true)"
  igual "sin IPs privadas reales (usar 192.0.2.x, RFC 5737)" "$ips" ""
  # Lista local, NO publicada: tests/personal-strings.txt (una palabra por linea)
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
