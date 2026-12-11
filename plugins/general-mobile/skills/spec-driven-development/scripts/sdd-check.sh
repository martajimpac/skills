#!/usr/bin/env bash
# Comprueba que un proyecto está listo para el flujo SDD antes de empezar.
# Lo ejecuta la skill spec-driven-development como primer paso y el comando /sdd_init.
#
# Uso: sdd-check.sh [ruta-del-proyecto] [nombre-de-la-funcionalidad]
# Salida: líneas [OK], [AVISO] y [ERROR], el estado de cada funcionalidad
# (docs/features/*/TASKS.json) y un resultado final.
# Código de salida: 0 si no hay errores (puede haber avisos), 1 si hay algún error.

root="${1:-${CLAUDE_PROJECT_DIR:-${CURSOR_PROJECT_DIR:-$PWD}}}"
feature="${2:-}"
skill_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

errors=0; warnings=0
ok()   { echo "  [OK]    $*"; }
warn() { echo "  [AVISO] $*"; warnings=$((warnings + 1)); }
err()  { echo "  [ERROR] $*"; errors=$((errors + 1)); }

cd "$root" 2>/dev/null || { echo "SDD check: no se puede abrir el proyecto '$root'."; exit 1; }
echo "SDD check: $(pwd)"

# 1. Tipo de proyecto
if { [ -f settings.gradle ] || [ -f settings.gradle.kts ]; }; then ok "Proyecto Android/KMP"
elif compgen -G "*.xcodeproj" >/dev/null || compgen -G "*.xcworkspace" >/dev/null || [ -f Package.swift ]; then ok "Proyecto iOS"
elif [ -f pubspec.yaml ]; then ok "Proyecto Flutter"
elif [ -f package.json ] && grep -q '"react-native"' package.json; then ok "Proyecto React Native"
else warn "No parece un proyecto mobile (Android/KMP, iOS, Flutter o React Native)."
fi

if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then ok "Repositorio Git"
else warn "No es un repositorio Git: no se podrá seguir el rastro de los cambios."
fi

# 2. Documentos de la skill
missing=()
for f in GENERIC_RULES.md MOBILE_GUIDELINES.md SPEC_TEMPLATE.md PLAN_TEMPLATE.md TASKS_TEMPLATE.json; do
  [ -f "$skill_dir/references/$f" ] || missing+=("$f")
done
if [ ${#missing[@]} -eq 0 ]; then ok "Referencias de la skill completas ($skill_dir/references)"
else err "Faltan referencias de la skill: ${missing[*]}. Actualiza general-mobile y ejecuta ias sdd."
fi

# 3. Preparación con ias sdd (o /sdd_mobile)
client_dir=""
for d in .claude .cursor; do [ -f "$d/general-mobile.version" ] && { client_dir="$d"; break; }; done
if [ -n "$client_dir" ]; then
  ok "Proyecto preparado con ias sdd ($(sed -n 's/^version=//p' "$client_dir/general-mobile.version" | tr -d '\r') en $client_dir)"
else
  warn "El proyecto no se ha preparado. Ejecuta ias sdd en una terminal, desde la carpeta del proyecto, para copiar agentes, skills y reglas."
fi

# 4. Agentes SDD
missing=()
for a in requirements-analyst android-architect android-developer code-reviewer; do
  found=0
  for d in .claude/agents .cursor/agents "$HOME/.claude/agents" "$skill_dir/../../agents"; do
    [ -f "$d/$a.md" ] && { found=1; break; }
  done
  [ $found = 1 ] || missing+=("$a")
done
if [ ${#missing[@]} -eq 0 ]; then ok "Agentes SDD disponibles"
else warn "Faltan agentes SDD: ${missing[*]}. Ejecuta ias sdd; sin ellos el agente principal hará su trabajo."
fi

# 5. Reglas en AGENTS.md
if [ -f AGENTS.md ] && grep -qF "<!-- general-mobile:rules:begin -->" AGENTS.md; then ok "Reglas de general-mobile en AGENTS.md"
else warn "AGENTS.md no tiene las reglas de general-mobile. Ejecuta ias sdd."
fi

# 6. MobiAI Brain (obligatorio para SDD) y Graph
mobiai_bin="$(command -v mobiai 2>/dev/null)"
if [ -z "$mobiai_bin" ]; then
  for c in "$HOME/.mobiai/bin/mobiai" "$HOME/.mobiai/bin/mobiai.exe" "${USERPROFILE:-}/.mobiai/bin/mobiai.exe"; do
    [ -x "$c" ] && { mobiai_bin="$c"; break; }
  done
fi
if [ -z "$mobiai_bin" ]; then
  err "No se encuentra el CLI mobiai y SDD necesita MobiAI Brain. Instálalo: iwr -useb https://mobiai.dev/install.ps1 | iex"
elif [ ! -f .mobiai/brain/config.json ]; then
  err "MobiAI Brain no está inicializado en el proyecto. Ejecuta ias sdd (o mobiai brain init)."
else
  ok "MobiAI Brain inicializado"
  [ -f .mobiai/brain/scan.json ] || warn "MobiAI Brain no tiene escaneo. Ejecuta ias sdd (o mobiai brain scan)."
  if [ -f .mobiai/graph/index.json ]; then ok "MobiAI Graph inicializado"
  else warn "MobiAI Graph no está inicializado. Ejecuta ias sdd (o mobiai graph init)."
  fi
fi

# 7. Documentos antiguos
[ -d ai-docs/features ] && warn "Hay documentos en ai-docs/features. Muévelos a docs/features para que SDD los encuentre."
for t in docs/features/*/TASKS.md; do
  [ -f "$t" ] || continue
  [ -f "$(dirname "$t")/TASKS.json" ] || warn "$(dirname "$t") tiene TASKS.md pero no TASKS.json: pásalo a TASKS.json."
done

# 8. Estado de las funcionalidades (TASKS.json)
json_tool=""
for t in python3 python node; do
  if [ "$t" = node ]; then command -v node >/dev/null 2>&1 && json_tool=node
  else "$t" -c "import json" >/dev/null 2>&1 && json_tool="$t"; fi
  [ -n "$json_tool" ] && break
done

summarize_py='
import json, sys
path = sys.argv[1]
try:
    with open(path, encoding="utf-8-sig") as f: d = json.load(f)
except Exception as e:
    print("ERROR JSON no válido: %s" % e); sys.exit(0)
problems = [k for k in ("feature", "useSdd", "stage", "approvals", "tasks") if k not in d]
if problems: print("ERROR faltan campos: " + ", ".join(problems)); sys.exit(0)
if not isinstance(d["useSdd"], bool): print("ERROR useSdd debe ser true o false"); sys.exit(0)
tasks = d["tasks"] if isinstance(d["tasks"], list) else []
bad = [t.get("id", "?") for t in tasks if t.get("status") not in ("pending", "in_progress", "done", "blocked")]
if bad: print("ERROR estado de tarea no válido en: " + " ".join(bad)); sys.exit(0)
done = [t for t in tasks if t.get("status") == "done"]
pending = [t.get("id", "?") for t in tasks if t.get("status") != "done"]
a = d["approvals"] if isinstance(d["approvals"], dict) else {}
appr = "spec=%s plan=%s impl=%s" % tuple("si" if a.get(k) else "no" for k in ("spec", "plan", "implementation"))
print("OK useSdd=%s, etapa=%s, aprobaciones: %s, tareas hechas %d/%d%s" % (
    "true" if d["useSdd"] else "false", d["stage"], appr, len(done), len(tasks),
    (", pendientes: " + " ".join(pending)) if pending else ""))
'
summarize_js='
const fs = require("fs");
let d;
try { d = JSON.parse(fs.readFileSync(process.argv[1], "utf8").replace(/^﻿/, "")); }
catch (e) { console.log("ERROR JSON no válido: " + e.message); process.exit(0); }
const problems = ["feature", "useSdd", "stage", "approvals", "tasks"].filter(k => !(k in d));
if (problems.length) { console.log("ERROR faltan campos: " + problems.join(", ")); process.exit(0); }
if (typeof d.useSdd !== "boolean") { console.log("ERROR useSdd debe ser true o false"); process.exit(0); }
const tasks = Array.isArray(d.tasks) ? d.tasks : [];
const bad = tasks.filter(t => !["pending", "in_progress", "done", "blocked"].includes(t.status)).map(t => t.id || "?");
if (bad.length) { console.log("ERROR estado de tarea no válido en: " + bad.join(" ")); process.exit(0); }
const done = tasks.filter(t => t.status === "done");
const pending = tasks.filter(t => t.status !== "done").map(t => t.id || "?");
const a = d.approvals || {};
const yn = k => a[k] ? "si" : "no";
console.log(`OK useSdd=${d.useSdd}, etapa=${d.stage}, aprobaciones: spec=${yn("spec")} plan=${yn("plan")} impl=${yn("implementation")}, tareas hechas ${done.length}/${tasks.length}` + (pending.length ? ", pendientes: " + pending.join(" ") : ""));
'

echo "Funcionalidades (docs/features):"
count=0
for f in docs/features/*/TASKS.json; do
  [ -f "$f" ] || continue
  count=$((count + 1))
  name="$(basename "$(dirname "$f")")"
  if [ -z "$json_tool" ]; then
    warn "$name: no hay python ni node para validar TASKS.json."
    continue
  fi
  if [ "$json_tool" = node ]; then line="$(node -e "$summarize_js" "$f" 2>&1)"
  else line="$(PYTHONIOENCODING=utf-8 "$json_tool" -c "$summarize_py" "$f" 2>&1)"; fi
  case "$line" in
    OK*) ok "$name: ${line#OK }" ;;
    *)   err "$name/TASKS.json: ${line#ERROR }" ;;
  esac
done
[ $count -eq 0 ] && echo "  (ninguna todavía)"

# 9. Lista global de funcionalidades (docs/features/features.json)
if [ -n "$json_tool" ]; then
  if [ "$json_tool" = node ]; then out="$(node "$skill_dir/scripts/features.js" check "$PWD" 2>&1)"
  else out="$(PYTHONIOENCODING=utf-8 "$json_tool" "$skill_dir/scripts/features.py" check "$PWD" 2>&1)"; fi
  while IFS= read -r line; do
    case "$line" in
      OK\ *)    ok "${line#OK }" ;;
      WARN\ *)  warn "${line#WARN }" ;;
      ERROR\ *) err "${line#ERROR }" ;;
      INFO\ *)  echo "          ${line#INFO }" ;;
      "") ;;
      *)        err "features.json: $line" ;;
    esac
  done <<< "$out"
fi

if [ -n "$feature" ]; then
  if [ -f "docs/features/$feature/TASKS.json" ]; then echo "Funcionalidad '$feature': existe; continúa desde su TASKS.json."
  else echo "Funcionalidad '$feature': nueva; crea docs/features/$feature/TASKS.json a partir de references/TASKS_TEMPLATE.json y añádela a docs/features/features.json."
  fi
fi

if [ $errors -gt 0 ]; then echo "Resultado: BLOQUEADO ($errors errores, $warnings avisos). Corrige los errores antes de empezar el flujo SDD."; exit 1
elif [ $warnings -gt 0 ]; then echo "Resultado: LISTO CON AVISOS ($warnings avisos)."
else echo "Resultado: LISTO."
fi
exit 0
