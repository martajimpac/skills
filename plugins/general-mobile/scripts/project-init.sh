#!/usr/bin/env bash
# Prepara un proyecto mobile con el plugin general-mobile (Claude Code o Cursor).
# Lo lanza `ias sdd` desde la terminal (o el comando /sdd_mobile); no hay hook ni monitor automático.
#   1. Copia los agentes SDD del plugin a .claude/agents (Claude Code) o .cursor/agents (Cursor).
#   2. Copia las skills del plugin a .claude/skills (Claude Code) o .cursor/skills (Cursor).
#   3. Inicializa MobiAI Brain (init + scan) y Graph si MobiAI está instalado.
#   4. Pone las reglas de RULES.md del plugin al principio de AGENTS.md (lo crea si no existe).
#   5. Crea docs/features/features.json (lista global de funcionalidades) si no existe y
#      genera docs/features/TASKS_GENERAL.md con el progreso de cada una.
#
# Guarda la versión aplicada en .claude/general-mobile.version (o .cursor/...). Si ya
# existe, trata la ejecución como actualización: sobrescribe solo los agentes y las skills
# que no se han modificado a mano desde que los copió el plugin (hash guardado en la marca),
# actualiza AGENTS.md y completa MobiAI si falta algo (nunca lo reinicializa).
#
# Uso: project-init.sh [claude|cursor] [ruta-del-proyecto]
# Saltar pasos: SDD_AGENTS_AUTO_COPY=0 (agentes) / SDD_SKILLS_AUTO_COPY=0 (skills) /
#   MOBIAI_AUTO_INIT=0 (MobiAI) / AGENTS_MD_AUTO_RULES=0 (AGENTS.md) /
#   SDD_FEATURES_AUTO_INIT=0 (features.json y TASKS_GENERAL.md).

client="${1:-claude}"
plugin_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cr="$(printf '\r')"

say() { echo "$*"; }

root="${2:-${CLAUDE_PROJECT_DIR:-${CURSOR_PROJECT_DIR:-$PWD}}}"
cd "$root" 2>/dev/null || { say "general-mobile: no se puede abrir el proyecto '$root'."; exit 1; }

# Solo en proyectos móviles, para no tocar carpetas cualquiera.
is_mobile_project() {
  # Android / KMP
  { [ -f settings.gradle ] || [ -f settings.gradle.kts ]; } && return 0
  # iOS
  { compgen -G "*.xcodeproj" >/dev/null || compgen -G "*.xcworkspace" >/dev/null; } && return 0
  [ -f Package.swift ] && return 0
  # Flutter
  [ -f pubspec.yaml ] && return 0
  # React Native
  [ -f package.json ] && grep -q '"react-native"' package.json && return 0
  return 1
}
if ! is_mobile_project; then
  say "general-mobile: '$root' no parece un proyecto mobile (Android/KMP, iOS, Flutter o React Native); no se ha hecho nada."
  exit 1
fi

# Versión del plugin y marca del proyecto.
if [ "$client" = "cursor" ]; then
  client_dir=".cursor"; manifest="$plugin_root/.cursor-plugin/plugin.json"
else
  client_dir=".claude"; manifest="$plugin_root/.claude-plugin/plugin.json"
fi
plugin_version="$(tr -d '\n' < "$manifest" 2>/dev/null \
  | sed -n 's/.*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')"
[ -n "$plugin_version" ] || plugin_version="desconocida"
marker="$client_dir/general-mobile.version"
installed_version=""
[ -f "$marker" ] && installed_version="$(sed -n 's/^version=//p' "$marker" | tr -d "$cr")"

if [ -z "$installed_version" ]; then mode="install"; else mode="update"; fi

hash_of() { cksum < "$1" | cut -d' ' -f1-2; }
recorded_hash() { sed -n "s/^agent $1 //p" "$marker" 2>/dev/null | tr -d "$cr"; }
# Hash de una carpeta: ruta relativa y cksum de cada archivo, en orden estable.
dir_hash_of() {
  ( cd "$1" && find . -type f | LC_ALL=C sort | while IFS= read -r f; do
      printf '%s %s
' "$f" "$(cksum < "$f" | cut -d' ' -f1-2)"
    done ) | cksum | cut -d' ' -f1-2
}
recorded_skill_hash() { sed -n "s/^skill $1 //p" "$marker" 2>/dev/null | tr -d "$cr"; }
same_dir() { diff -rq "$1" "$2" >/dev/null 2>&1; }

done_items=()
new_marker=("version=$plugin_version")

# 1. Agentes SDD
if [ "${SDD_AGENTS_AUTO_COPY:-1}" != "0" ] && [ -d "$plugin_root/agents" ]; then
  agents_dir="$client_dir/agents"
  copied=(); updated=(); kept=()
  for src in "$plugin_root"/agents/*.md; do
    [ -f "$src" ] || continue
    name="$(basename "$src")"
    dest="$agents_dir/$name"
    if [ ! -e "$dest" ]; then
      mkdir -p "$agents_dir" && cp "$src" "$dest" && copied+=("${name%.md}")
    elif cmp -s "$src" "$dest"; then
      :  # ya está al día
    elif [ "$mode" = "update" ] && [ "$(recorded_hash "$name")" = "$(hash_of "$dest")" ]; then
      # Sin cambios manuales desde que lo copió el plugin: se actualiza.
      cp "$src" "$dest" && updated+=("${name%.md}")
    else
      kept+=("${name%.md}")
    fi
    # Solo se registran los agentes que coinciden con los del plugin; los modificados
    # a mano quedan sin registrar y no se sobrescriben en futuras actualizaciones.
    [ -f "$dest" ] && cmp -s "$src" "$dest" && new_marker+=("agent $name $(hash_of "$dest")")
  done
  [ ${#copied[@]} -gt 0 ] && done_items+=("agentes copiados a $agents_dir: ${copied[*]}")
  [ ${#updated[@]} -gt 0 ] && done_items+=("agentes actualizados en $agents_dir: ${updated[*]}")
  [ "$mode" = "update" ] && [ ${#kept[@]} -gt 0 ] && \
    done_items+=("agentes con cambios propios, no sobrescritos: ${kept[*]}")
fi

# 2. Skills del plugin
if [ "${SDD_SKILLS_AUTO_COPY:-1}" != "0" ] && [ -d "$plugin_root/skills" ]; then
  skills_dir="$client_dir/skills"
  copied=(); updated=(); kept=()
  for src in "$plugin_root"/skills/*/; do
    src="${src%/}"
    [ -f "$src/SKILL.md" ] || continue
    name="$(basename "$src")"
    dest="$skills_dir/$name"
    if [ ! -e "$dest" ]; then
      mkdir -p "$skills_dir" && cp -R "$src" "$dest" && copied+=("$name")
    elif same_dir "$src" "$dest"; then
      :  # ya está al día
    elif [ "$mode" = "update" ] && [ "$(recorded_skill_hash "$name")" = "$(dir_hash_of "$dest")" ]; then
      # Sin cambios manuales desde que la copió el plugin: se actualiza.
      rm -rf "$dest" && cp -R "$src" "$dest" && updated+=("$name")
    else
      kept+=("$name")
    fi
    # Igual que con los agentes: solo se registran las skills idénticas a las del plugin.
    [ -d "$dest" ] && same_dir "$src" "$dest" && new_marker+=("skill $name $(dir_hash_of "$dest")")
  done
  [ ${#copied[@]} -gt 0 ] && done_items+=("skills copiadas a $skills_dir: ${copied[*]}")
  [ ${#updated[@]} -gt 0 ] && done_items+=("skills actualizadas en $skills_dir: ${updated[*]}")
  [ ${#kept[@]} -gt 0 ] && \
    done_items+=("skills con cambios propios o que ya existían, no sobrescritas: ${kept[*]}")
fi

# 3. MobiAI Brain y Graph (solo los pasos que falten; nunca se reinicializa).
# Si mobiai no está en el PATH del hook, se busca en su ruta de instalación.
mobiai_bin="$(command -v mobiai 2>/dev/null)"
if [ -z "$mobiai_bin" ]; then
  for c in "$HOME/.mobiai/bin/mobiai" "$HOME/.mobiai/bin/mobiai.exe" \
           "${USERPROFILE:-}/.mobiai/bin/mobiai.exe"; do
    [ -x "$c" ] && { mobiai_bin="$c"; break; }
  done
fi
if [ "${MOBIAI_AUTO_INIT:-1}" != "0" ] && [ -n "$mobiai_bin" ]; then
  if [ ! -f ".mobiai/brain/config.json" ]; then
    "$mobiai_bin" brain init -y --root "$root" >&2 && done_items+=("MobiAI brain init")
  fi
  if [ -f ".mobiai/brain/config.json" ] && [ ! -f ".mobiai/brain/scan.json" ]; then
    "$mobiai_bin" brain scan -y --root "$root" >&2 && done_items+=("MobiAI brain scan")
  fi
  if [ ! -f ".mobiai/graph/index.json" ]; then
    "$mobiai_bin" graph init -y --root "$root" >&2 && done_items+=("MobiAI graph init")
  fi
elif [ "${MOBIAI_AUTO_INIT:-1}" != "0" ]; then
  say "general-mobile: no se encontró el CLI mobiai; MobiAI Brain y Graph no se han inicializado."
fi

# 4. AGENTS.md con las reglas de RULES.md
# Las reglas van al principio de AGENTS.md, entre marcadores: si AGENTS.md no
# existe se crea; si existe, el bloque se coloca (o se mueve) arriba del todo y
# se actualiza con el contenido actual de RULES.md, conservando el resto.
rules_file="$plugin_root/RULES.md"
if [ "${AGENTS_MD_AUTO_RULES:-1}" != "0" ] && [ -f "$rules_file" ]; then
  begin_mark="<!-- general-mobile:rules:begin -->"
  end_mark="<!-- general-mobile:rules:end -->"
  had_file=0; had_block=0
  [ -e AGENTS.md ] && had_file=1
  [ $had_file = 1 ] && grep -qF "$begin_mark" AGENTS.md && had_block=1
  tmp="$(mktemp)"
  {
    echo "$begin_mark"
    tr -d "$cr" < "$rules_file"
    echo
    echo "$end_mark"
    if [ $had_file = 1 ]; then
      # Resto de AGENTS.md sin el bloque anterior ni las líneas en blanco iniciales.
      rest="$(tr -d "$cr" < AGENTS.md | awk -v b="$begin_mark" -v e="$end_mark" '
        $0 == b { skip = 1; next }
        $0 == e { skip = 0; next }
        skip { next }
        !started && $0 ~ /^[[:space:]]*$/ { next }
        { started = 1; print }
      ')"
      [ -n "$rest" ] && { echo; printf '%s\n' "$rest"; }
    fi
  } > "$tmp"
  if [ $had_file = 0 ]; then
    cat "$tmp" > AGENTS.md && done_items+=("AGENTS.md creado con las reglas de RULES.md")
  elif ! cmp -s "$tmp" AGENTS.md; then
    if [ $had_block = 1 ]; then msg="reglas de RULES.md actualizadas al principio de AGENTS.md"
    else msg="reglas de RULES.md añadidas al principio de AGENTS.md"; fi
    cat "$tmp" > AGENTS.md && done_items+=("$msg")
  fi
  rm -f "$tmp"
fi

# 5. Lista global de funcionalidades (docs/features/features.json), solo si no existe.
# Se rellena con las funcionalidades que ya tienen docs/features/<nombre>/TASKS.json.
features_scripts="$plugin_root/skills/spec-driven-development/scripts"
run_features() {
  local t
  for t in python3 python; do
    if "$t" -c "import json" >/dev/null 2>&1; then
      PYTHONIOENCODING=utf-8 "$t" "$features_scripts/features.py" "$1" "$PWD" 2>&1; return
    fi
  done
  if command -v node >/dev/null 2>&1; then node "$features_scripts/features.js" "$1" "$PWD" 2>&1; fi
}
if [ "${SDD_FEATURES_AUTO_INIT:-1}" != "0" ] && [ ! -f docs/features/features.json ]; then
  features_out="$(run_features init)"
  case "$features_out" in
    "INFO features.json creado"*) done_items+=("docs/features/features.json creado (lista global de funcionalidades) con ${features_out#INFO features.json creado con }") ;;
    "") say "general-mobile: no hay python ni node; no se ha creado docs/features/features.json." ;;
    *) say "general-mobile: no se pudo crear docs/features/features.json: $features_out" ;;
  esac
fi
# Vista con el progreso (docs/features/TASKS_GENERAL.md): se regenera siempre.
if [ "${SDD_FEATURES_AUTO_INIT:-1}" != "0" ] && [ -f docs/features/features.json ]; then
  general_out="$(run_features sync)"
  case "$general_out" in
    "INFO TASKS_GENERAL.md actualizado"*) done_items+=("docs/features/TASKS_GENERAL.md generado con el progreso de las tareas grandes") ;;
    "INFO "*) ;;
    "") say "general-mobile: no hay python ni node; no se ha generado docs/features/TASKS_GENERAL.md." ;;
    *) say "general-mobile: no se pudo generar docs/features/TASKS_GENERAL.md: $general_out" ;;
  esac
fi

# Marca con la versión aplicada.
mkdir -p "$client_dir" && printf '%s\n' "${new_marker[@]}" > "$marker"

if [ "$mode" = "install" ]; then
  say "general-mobile $plugin_version preparado en el proyecto:"
elif [ "$installed_version" = "$plugin_version" ]; then
  say "general-mobile $plugin_version revisado en el proyecto:"
else
  say "general-mobile actualizado de $installed_version a $plugin_version en el proyecto:"
fi
if [ ${#done_items[@]} -gt 0 ]; then
  for item in "${done_items[@]}"; do say "  - $item"; done
else
  say "  - todo estaba ya al día"
fi
exit 0
