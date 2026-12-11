// Lista global de funcionalidades: docs/features/features.json.
//
// Uso:
//   node features.js init  <raíz-del-proyecto>   Crea features.json si no existe, a partir de docs/features/*/TASKS.json.
//   node features.js check <raíz-del-proyecto>   Valida features.json y su coherencia con cada TASKS.json.
//
// Salida: una línea por resultado, con prefijo OK, WARN, ERROR o INFO (la interpreta sdd-check.sh).
// Mantener en sincronía con features.py (misma lógica, para equipos sin Python).
const fs = require("fs");
const path = require("path");

const STATUSES = ["pending", "in_progress", "done", "blocked"];
const REL = "docs/features/features.json";

const now = () => new Date().toISOString().replace(/\.\d{3}Z$/, "Z");
const load = p => JSON.parse(fs.readFileSync(p, "utf8").replace(/^﻿/, ""));
const isDir = p => { try { return fs.statSync(p).isDirectory(); } catch (e) { return false; } };
const isFile = p => { try { return fs.statSync(p).isFile(); } catch (e) { return false; } };

function featureDirs(root) {
  const base = path.join(root, "docs", "features");
  if (!isDir(base)) return [];
  return fs.readdirSync(base).filter(d => isDir(path.join(base, d))).sort();
}

function tasksOf(root, name) {
  const p = path.join(root, "docs", "features", name, "TASKS.json");
  if (!isFile(p)) return null;
  try { return load(p); } catch (e) { return null; }
}

function init(root) {
  const p = path.join(root, REL);
  if (fs.existsSync(p)) { console.log("INFO features.json ya existe; no se modifica"); return; }
  const features = [];
  for (const name of featureDirs(root)) {
    const t = tasksOf(root, name);
    if (!t) continue;
    features.push({
      name,
      title: t.request || name,
      description: "",
      status: t.stage === "done" ? "done" : "in_progress",
      sdd: t.useSdd === undefined ? true : !!t.useSdd,
    });
  }
  fs.mkdirSync(path.dirname(p), { recursive: true });
  fs.writeFileSync(p, JSON.stringify({ schemaVersion: 1, features, updatedAt: now() }, null, 2) + "\n", "utf8");
  console.log(`INFO features.json creado con ${features.length} funcionalidades`);
}

function check(root) {
  const p = path.join(root, REL);
  const dirs = featureDirs(root).filter(d => isFile(path.join(root, "docs", "features", d, "TASKS.json")));
  if (!isFile(p)) { console.log(`WARN No hay lista global de funcionalidades (${REL}). Ejecuta ias sdd para crearla.`); return; }
  let d;
  try { d = load(p); } catch (e) { console.log("ERROR features.json no es JSON válido: " + e.message); return; }
  const feats = d.features;
  if (!Array.isArray(feats)) { console.log('ERROR features.json: falta la lista "features"'); return; }
  const names = [], bad = [];
  feats.forEach((f, i) => {
    if (!f || typeof f !== "object" || !f.name || !STATUSES.includes(f.status) || !("title" in f)) {
      bad.push(f && f.name ? String(f.name) : "#" + (i + 1));
    } else names.push(f.name);
  });
  if (bad.length) {
    console.log(`ERROR features.json: entradas sin name/title o con status no válido (${STATUSES.join("/")}): ${bad.join(" ")}`);
    return;
  }
  const dup = [...new Set(names.filter((n, i) => names.indexOf(n) !== i))].sort();
  if (dup.length) console.log("ERROR features.json: nombres repetidos: " + dup.join(" "));
  const inProgress = feats.filter(f => f.status === "in_progress").map(f => f.name);
  if (inProgress.length > 1) {
    console.log(`ERROR features.json: solo puede haber una funcionalidad in_progress y hay ${inProgress.length}: ${inProgress.join(" ")}. Termina o pasa a blocked las demás.`);
  }
  const missing = dirs.filter(n => !names.includes(n));
  if (missing.length) console.log("ERROR features.json: faltan funcionalidades que tienen carpeta en docs/features: " + missing.join(" "));
  for (const f of feats) {
    const t = tasksOf(root, f.name);
    if (!t) continue;
    if (f.status === "done" && t.stage !== "done") {
      console.log(`ERROR features.json: ${f.name} está done pero su TASKS.json está en la etapa ${t.stage}`);
    } else if ((f.status === "pending" || f.status === "in_progress") && t.stage === "done") {
      console.log(`WARN features.json: ${f.name} está ${f.status} pero su TASKS.json ya está en done`);
    }
  }
  const c = s => feats.filter(f => f.status === s).length;
  console.log(`OK Lista global de funcionalidades: ${feats.length} (${c("done")} hechas, ${c("in_progress")} en curso, ${c("pending")} pendientes, ${c("blocked")} bloqueadas)`);
  feats.filter(f => f.status === "in_progress").forEach(f => console.log("INFO En curso: " + f.name));
  feats.filter(f => f.status === "blocked").forEach(f => console.log(`INFO Bloqueada: ${f.name} (${f.blockedReason || "sin motivo"})`));
  const pending = feats.filter(f => f.status === "pending").map(f => f.name);
  if (pending.length) {
    console.log("INFO Pendientes, en orden: " + pending.join(" "));
    console.log("INFO Siguiente pendiente: " + pending[0]);
  }
}

const [cmd, root] = process.argv.slice(2);
if (!root || !["init", "check"].includes(cmd)) { console.log("ERROR uso: node features.js init|check <raíz-del-proyecto>"); process.exit(2); }
(cmd === "init" ? init : check)(root);
