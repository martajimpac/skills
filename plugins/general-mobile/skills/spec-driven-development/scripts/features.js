// Lista global de tareas grandes (funcionalidades): docs/features/features.json y TASKS_GENERAL.md.
//
// Uso:
//   node features.js init  <raíz-del-proyecto>   Crea features.json si no existe, a partir de docs/features/*/TASKS.json.
//   node features.js check <raíz-del-proyecto>   Valida features.json y su coherencia con cada TASKS.json.
//   node features.js sync  <raíz-del-proyecto>   Genera docs/features/TASKS_GENERAL.md con el progreso de cada tarea grande.
//
// Salida: una línea por resultado, con prefijo OK, WARN, ERROR o INFO (la interpreta sdd-check.sh).
// Mantener en sincronía con features.py (misma lógica, para equipos sin Python).
const fs = require("fs");
const path = require("path");

const STATUSES = ["pending", "in_progress", "done", "blocked"];
const REL = "docs/features/features.json";
const REL_GENERAL = "docs/features/TASKS_GENERAL.md";
const STAGES = {
  spec: "especificación", plan: "plan técnico", tasks: "tareas",
  implementation: "implementación", validation: "validación", done: "terminada",
};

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

// Spec general del proyecto: SPEC.md en la raíz o en docs/ (sin distinguir mayúsculas).
function generalSpec(root) {
  for (const folder of ["", "docs"]) {
    const base = path.join(root, folder);
    if (!isDir(base)) continue;
    for (const name of fs.readdirSync(base).sort()) {
      if (name.toLowerCase() === "spec.md" && isFile(path.join(base, name))) return folder ? folder + "/" + name : name;
    }
  }
  return null;
}

// Devuelve [datos, error]. Si hay error, los datos no se pueden usar.
function readList(root) {
  let d;
  try { d = load(path.join(root, REL)); } catch (e) { return [null, "features.json no es JSON válido: " + e.message]; }
  const feats = d && d.features;
  if (!Array.isArray(feats)) return [null, 'features.json: falta la lista "features"'];
  const bad = [];
  feats.forEach((f, i) => {
    if (!f || typeof f !== "object" || !f.name || !STATUSES.includes(f.status) || !("title" in f)) {
      bad.push(f && f.name ? String(f.name) : "#" + (i + 1));
    }
  });
  if (bad.length) return [null, `features.json: entradas sin name/title o con status no válido (${STATUSES.join("/")}): ${bad.join(" ")}`];
  return [d, null];
}

const percent = (done, total) => total ? Math.floor(done * 100 / total) : 0;
const oneLine = v => String(v).trim().split(/\s+/).join(" ");

// Una tarea grande, con el progreso calculado a partir de su TASKS.json.
function entry(root, f, mark) {
  const lines = [`${mark} **${oneLine(f.title)}** (\`${f.name}\`)`];
  const t = tasksOf(root, f.name);
  if (t && typeof t === "object" && !Array.isArray(t)) {
    const tasks = Array.isArray(t.tasks) ? t.tasks : [];
    const done = tasks.filter(x => x && x.status === "done").length;
    let progress = tasks.length ? `${done}/${tasks.length} tareas (${percent(done, tasks.length)}%)` : "sin tareas definidas";
    if (f.status !== "done") progress += `, etapa: ${STAGES[t.stage] || t.stage}`;
    lines[0] += ": " + progress;
  }
  if (f.status === "blocked") lines.push("  - Bloqueada: " + oneLine(f.blockedReason || "sin motivo"));
  if (f.description) lines.push("  - " + oneLine(f.description));
  if (f.source) lines.push("  - Spec general: " + oneLine(f.source));
  return lines;
}

function render(root, d) {
  const feats = d.features;
  const done = feats.filter(f => f.status === "done").length;
  const out = ["# TASKS GENERAL", "",
    "> Archivo generado a partir de `features.json` y de cada `TASKS.json`. No lo edites a mano: se sobrescribe.", "",
    `**Progreso: ${done}/${feats.length} tareas grandes hechas (${percent(done, feats.length)}%)**`];
  if (d.generalSpec) out.push("", `Spec general: [${d.generalSpec}](../../${d.generalSpec})`);
  for (const [status, title, mark] of [["in_progress", "En curso", "- [ ]"], ["blocked", "Bloqueadas", "- [ ]"],
    ["pending", "Pendientes, en orden", "- [ ]"], ["done", "Hechas", "- [x]"]]) {
    const group = feats.filter(f => f.status === status);
    if (!group.length) continue;
    out.push("", "## " + title, "");
    for (const f of group) out.push(...entry(root, f, mark));
  }
  return out.join("\n") + "\n";
}

function readGeneral(root) {
  const p = path.join(root, REL_GENERAL);
  return isFile(p) ? fs.readFileSync(p, "utf8").replace(/^\uFEFF/, "").replace(/\r\n/g, "\n") : null;
}

function sync(root) {
  if (!isFile(path.join(root, REL))) { console.log(`ERROR No existe ${REL}. Ejecuta ias sdd para crearlo.`); return; }
  const [d, error] = readList(root);
  if (error) { console.log("ERROR " + error); return; }
  const text = render(root, d);
  if (readGeneral(root) === text) { console.log("INFO TASKS_GENERAL.md ya estaba al día"); return; }
  fs.writeFileSync(path.join(root, REL_GENERAL), text, "utf8");
  console.log("INFO TASKS_GENERAL.md actualizado");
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
  const [d, error] = readList(root);
  if (error) { console.log("ERROR " + error); return; }
  const feats = d.features;
  const names = feats.map(f => f.name);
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
  const spec = generalSpec(root);
  if (spec && !d.generalSpec) console.log(`WARN Hay un spec general (${spec}) y sus tareas grandes aún no se han pasado a features.json.`);
  if (readGeneral(root) !== render(root, d)) {
    console.log("WARN TASKS_GENERAL.md no existe o no está al día. Genéralo con features.py sync (o features.js sync).");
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
if (!root || !["init", "check", "sync"].includes(cmd)) { console.log("ERROR uso: node features.js init|check|sync <raíz-del-proyecto>"); process.exit(2); }
({ init, check, sync })[cmd](root);
