"""Lista global de tareas grandes (funcionalidades): docs/features/features.json y TASKS_GENERAL.md.

Uso:
  features.py init  <raíz-del-proyecto>   Crea features.json si no existe, a partir de docs/features/*/TASKS.json.
  features.py check <raíz-del-proyecto>   Valida features.json y su coherencia con cada TASKS.json.
  features.py sync  <raíz-del-proyecto>   Genera docs/features/TASKS_GENERAL.md con el progreso de cada tarea grande.

Salida: una línea por resultado, con prefijo OK, WARN, ERROR o INFO (la interpreta sdd-check.sh).
Mantener en sincronía con features.js (misma lógica, para equipos sin Python).
"""
import json
import os
import sys
from datetime import datetime, timezone

STATUSES = ("pending", "in_progress", "done", "blocked")
REL = "docs/features/features.json"
REL_GENERAL = "docs/features/TASKS_GENERAL.md"
STAGES = {"spec": "especificación", "plan": "plan técnico", "tasks": "tareas",
          "implementation": "implementación", "validation": "validación", "done": "terminada"}


def now():
    return datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def load(path):
    with open(path, encoding="utf-8-sig") as f:
        return json.load(f)


def feature_dirs(root):
    base = os.path.join(root, "docs", "features")
    if not os.path.isdir(base):
        return []
    return sorted(d for d in os.listdir(base) if os.path.isdir(os.path.join(base, d)))


def tasks_of(root, name):
    path = os.path.join(root, "docs", "features", name, "TASKS.json")
    if not os.path.isfile(path):
        return None
    try:
        return load(path)
    except Exception:
        return None


def general_spec(root):
    """Spec general del proyecto: SPEC.md en la raíz o en docs/ (sin distinguir mayúsculas)."""
    for folder in ("", "docs"):
        base = os.path.join(root, folder)
        if not os.path.isdir(base):
            continue
        for name in sorted(os.listdir(base)):
            if name.lower() == "spec.md" and os.path.isfile(os.path.join(base, name)):
                return folder + "/" + name if folder else name
    return None


def read_list(root):
    """Devuelve (datos, error). Si hay error, los datos no se pueden usar."""
    try:
        d = load(os.path.join(root, REL))
    except Exception as e:
        return None, "features.json no es JSON válido: %s" % e
    feats = d.get("features") if isinstance(d, dict) else None
    if not isinstance(feats, list):
        return None, "features.json: falta la lista \"features\""
    bad = []
    for i, f in enumerate(feats):
        if not isinstance(f, dict) or not f.get("name") or f.get("status") not in STATUSES or "title" not in f:
            bad.append(str(f.get("name") if isinstance(f, dict) and f.get("name") else "#%d" % (i + 1)))
    if bad:
        return None, "features.json: entradas sin name/title o con status no válido (%s): %s" % ("/".join(STATUSES), " ".join(bad))
    return d, None


def percent(done, total):
    return done * 100 // total if total else 0


def one_line(value):
    return " ".join(str(value).split())


def entry(root, f, mark):
    """Una tarea grande, con el progreso calculado a partir de su TASKS.json."""
    lines = ["%s **%s** (`%s`)" % (mark, one_line(f["title"]), f["name"])]
    t = tasks_of(root, f["name"])
    if isinstance(t, dict):
        tasks = t.get("tasks") if isinstance(t.get("tasks"), list) else []
        done = sum(1 for x in tasks if isinstance(x, dict) and x.get("status") == "done")
        progress = "%d/%d tareas (%d%%)" % (done, len(tasks), percent(done, len(tasks))) if tasks else "sin tareas definidas"
        stage = t.get("stage")
        if f["status"] != "done":
            progress += ", etapa: %s" % STAGES.get(stage, stage)
        lines[0] += ": " + progress
    if f["status"] == "blocked":
        lines.append("  - Bloqueada: " + one_line(f.get("blockedReason") or "sin motivo"))
    if f.get("description"):
        lines.append("  - " + one_line(f["description"]))
    if f.get("source"):
        lines.append("  - Spec general: " + one_line(f["source"]))
    return lines


def render(root, d):
    feats = d["features"]
    done = sum(1 for f in feats if f["status"] == "done")
    out = ["# TASKS GENERAL", "",
           "> Archivo generado a partir de `features.json` y de cada `TASKS.json`. No lo edites a mano: se sobrescribe.", "",
           "**Progreso: %d/%d tareas grandes hechas (%d%%)**" % (done, len(feats), percent(done, len(feats)))]
    if d.get("generalSpec"):
        out += ["", "Spec general: [%s](../../%s)" % (d["generalSpec"], d["generalSpec"])]
    for status, title, mark in (("in_progress", "En curso", "- [ ]"), ("blocked", "Bloqueadas", "- [ ]"),
                                ("pending", "Pendientes, en orden", "- [ ]"), ("done", "Hechas", "- [x]")):
        group = [f for f in feats if f["status"] == status]
        if group:
            out += ["", "## " + title, ""]
            for f in group:
                out += entry(root, f, mark)
    return "\n".join(out) + "\n"


def read_general(root):
    try:
        with open(os.path.join(root, REL_GENERAL), encoding="utf-8-sig") as f:
            return f.read()
    except OSError:
        return None


def sync(root):
    if not os.path.isfile(os.path.join(root, REL)):
        print("ERROR No existe %s. Ejecuta ias sdd para crearlo." % REL)
        return
    d, error = read_list(root)
    if error:
        print("ERROR " + error)
        return
    text = render(root, d)
    if read_general(root) == text:
        print("INFO TASKS_GENERAL.md ya estaba al día")
        return
    with open(os.path.join(root, REL_GENERAL), "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    print("INFO TASKS_GENERAL.md actualizado")


def init(root):
    path = os.path.join(root, REL)
    if os.path.exists(path):
        print("INFO features.json ya existe; no se modifica")
        return
    features = []
    for name in feature_dirs(root):
        t = tasks_of(root, name)
        if t is None:
            continue
        status = "done" if t.get("stage") == "done" else "in_progress"
        features.append({
            "name": name,
            "title": t.get("request", name),
            "description": "",
            "status": status,
            "sdd": bool(t.get("useSdd", True)),
        })
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        json.dump({"schemaVersion": 1, "features": features, "updatedAt": now()}, f, ensure_ascii=False, indent=2)
        f.write("\n")
    print("INFO features.json creado con %d funcionalidades" % len(features))


def check(root):
    path = os.path.join(root, REL)
    dirs = [d for d in feature_dirs(root) if os.path.isfile(os.path.join(root, "docs", "features", d, "TASKS.json"))]
    if not os.path.isfile(path):
        print("WARN No hay lista global de funcionalidades (%s). Ejecuta ias sdd para crearla." % REL)
        return
    d, error = read_list(root)
    if error:
        print("ERROR " + error)
        return
    feats = d["features"]
    names = [f["name"] for f in feats]
    dup = sorted({n for n in names if names.count(n) > 1})
    if dup:
        print("ERROR features.json: nombres repetidos: " + " ".join(dup))
    in_progress = [f["name"] for f in feats if f["status"] == "in_progress"]
    if len(in_progress) > 1:
        print("ERROR features.json: solo puede haber una funcionalidad in_progress y hay %d: %s. Termina o pasa a blocked las demás."
              % (len(in_progress), " ".join(in_progress)))
    missing = [n for n in dirs if n not in names]
    if missing:
        print("ERROR features.json: faltan funcionalidades que tienen carpeta en docs/features: " + " ".join(missing))
    for f in feats:
        t = tasks_of(root, f["name"])
        if t is None:
            continue
        stage = t.get("stage")
        if f["status"] == "done" and stage != "done":
            print("ERROR features.json: %s está done pero su TASKS.json está en la etapa %s" % (f["name"], stage))
        elif f["status"] in ("pending", "in_progress") and stage == "done":
            print("WARN features.json: %s está %s pero su TASKS.json ya está en done" % (f["name"], f["status"]))
    spec = general_spec(root)
    if spec and not d.get("generalSpec"):
        print("WARN Hay un spec general (%s) y sus tareas grandes aún no se han pasado a features.json." % spec)
    if read_general(root) != render(root, d):
        print("WARN TASKS_GENERAL.md no existe o no está al día. Genéralo con features.py sync (o features.js sync).")
    counts = {s: sum(1 for f in feats if f["status"] == s) for s in STATUSES}
    print("OK Lista global de funcionalidades: %d (%d hechas, %d en curso, %d pendientes, %d bloqueadas)"
          % (len(feats), counts["done"], counts["in_progress"], counts["pending"], counts["blocked"]))
    for f in feats:
        if f["status"] == "in_progress":
            print("INFO En curso: %s" % f["name"])
    for f in feats:
        if f["status"] == "blocked":
            reason = f.get("blockedReason") or "sin motivo"
            print("INFO Bloqueada: %s (%s)" % (f["name"], reason))
    pending = [f["name"] for f in feats if f["status"] == "pending"]
    if pending:
        print("INFO Pendientes, en orden: " + " ".join(pending))
        print("INFO Siguiente pendiente: " + pending[0])


if __name__ == "__main__":
    if len(sys.argv) < 3 or sys.argv[1] not in ("init", "check", "sync"):
        print("ERROR uso: features.py init|check|sync <raíz-del-proyecto>")
        sys.exit(2)
    {"init": init, "check": check, "sync": sync}[sys.argv[1]](sys.argv[2])
