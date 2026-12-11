"""Lista global de funcionalidades: docs/features/features.json.

Uso:
  features.py init  <raíz-del-proyecto>   Crea features.json si no existe, a partir de docs/features/*/TASKS.json.
  features.py check <raíz-del-proyecto>   Valida features.json y su coherencia con cada TASKS.json.

Salida: una línea por resultado, con prefijo OK, WARN, ERROR o INFO (la interpreta sdd-check.sh).
Mantener en sincronía con features.js (misma lógica, para equipos sin Python).
"""
import json
import os
import sys
from datetime import datetime, timezone

STATUSES = ("pending", "in_progress", "done", "blocked")
REL = "docs/features/features.json"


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
    try:
        d = load(path)
    except Exception as e:
        print("ERROR features.json no es JSON válido: %s" % e)
        return
    feats = d.get("features")
    if not isinstance(feats, list):
        print("ERROR features.json: falta la lista \"features\"")
        return
    names, bad = [], []
    for i, f in enumerate(feats):
        if not isinstance(f, dict) or not f.get("name") or f.get("status") not in STATUSES or "title" not in f:
            bad.append(str(f.get("name") if isinstance(f, dict) and f.get("name") else "#%d" % (i + 1)))
            continue
        names.append(f["name"])
    if bad:
        print("ERROR features.json: entradas sin name/title o con status no válido (%s): %s" % ("/".join(STATUSES), " ".join(bad)))
        return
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
    if len(sys.argv) < 3 or sys.argv[1] not in ("init", "check"):
        print("ERROR uso: features.py init|check <raíz-del-proyecto>")
        sys.exit(2)
    (init if sys.argv[1] == "init" else check)(sys.argv[2])
