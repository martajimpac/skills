# Flujo SDD y `ias sdd` en detalle

[← Volver al README](../README.md)

## Qué hace `general-mobile` y el comando `ias sdd`

`general-mobile` contiene:

| Qué | Dónde | Para qué |
|---|---|---|
| Skills (SDD, TDD, debugging, crashes, PRs, Brain, Graph, React Native…) | `plugins/general-mobile/skills/` | `ias sdd` **las copia al proyecto**, en `.claude/skills` (o `.cursor/skills`). |
| Agentes SDD (`requirements-analyst`, `android-architect`, `android-developer`, `code-reviewer`) | `plugins/general-mobile/agents/` | Plantillas que `ias sdd` copia al proyecto. |
| Reglas del proyecto | `plugins/general-mobile/RULES.md` | Texto que `ias sdd` pone al principio de `AGENTS.md`. |
| Script de preparación | `plugins/general-mobile/scripts/project-init.sh` | Hace el trabajo de `ias sdd` (y de `/sdd_mobile`). |
| Comando `/sdd_mobile` | `plugins/general-mobile/commands/sdd_mobile.md` | Lo mismo que `ias sdd`, desde el chat de Claude Code o Cursor. Útil si no tienes IAS instalado (por ejemplo, en Cursor o en otro equipo). |
| Comando `/sdd_init` | `plugins/general-mobile/commands/sdd_init.md` | Comprueba que el proyecto está listo para SDD. |
| Script de comprobación | `plugins/general-mobile/skills/spec-driven-development/scripts/sdd-check.sh` | Hace la comprobación. Lo ejecutan la skill SDD (siempre, al empezar), `ias sdd` y `/sdd_mobile` (al terminar) y `/sdd_init`. Va dentro de la skill para que se copie al proyecto con ella. |

Instalar el plugin **no modifica el proyecto**: hay que ejecutar `ias sdd`.

### Cómo usarlo

En una terminal, desde la carpeta del proyecto mobile (Android/KMP, iOS, Flutter o React Native), ejecuta:

```powershell
ias sdd
```

Ejecútalo:

- **Una vez en cada proyecto nuevo**, antes de `ias plugins`.
- **De nuevo cada vez que se actualice IA-SKILLS**, para que el proyecto reciba los agentes, las skills y las reglas nuevos.

Puedes ejecutarlo todas las veces que quieras: si ya está todo al día, no cambia nada.

Si no tienes IAS (por ejemplo, en Cursor o en un equipo sin IAS), instala `general-mobile` y ejecuta `/sdd_mobile` en el chat del proyecto: hace lo mismo. En Claude Code puede aparecer como `/general-mobile:sdd_mobile`.

### Qué hace, paso a paso

1. **Comprueba que es un proyecto mobile**: busca `settings.gradle(.kts)` (Android/KMP), `*.xcodeproj`, `*.xcworkspace` o `Package.swift` (iOS), `pubspec.yaml` (Flutter) o `react-native` en `package.json` (React Native). Si no encuentra ninguno, avisa y no hace nada.
2. **Copia los agentes SDD** a `.claude/agents` (o `.cursor/agents` con `--cursor`):
   - Si no existen, los copia.
   - Si existen y no los has tocado desde la última copia, los actualiza.
   - Si los has modificado a mano, **no los sobrescribe** y te lo indica.
3. **Copia todas las skills de `general-mobile`** (las de `general-mobile` que aparecen en [plugins.md](plugins.md), cada una con su carpeta completa: `SKILL.md`, `references/`, `scripts/`…) a `.claude/skills/<skill>` (o `.cursor/skills/<skill>`), con las mismas reglas que los agentes:
   - Si no existen, las copia.
   - Si existen y no las has tocado desde la última copia, las actualiza.
   - Si las has modificado a mano, o ya había en el proyecto una skill con ese nombre, **no las sobrescribe** y te lo indica.
4. **Inicializa MobiAI**, si el CLI `mobiai` está instalado: `mobiai brain init`, `mobiai brain scan` y `mobiai graph init`. Solo ejecuta los pasos que falten; nunca reinicializa lo que ya existe. `brain scan` puede tardar unos minutos.
5. **Pone las reglas de `RULES.md` al principio de `AGENTS.md`**, entre los marcadores `<!-- general-mobile:rules:begin -->` y `<!-- general-mobile:rules:end -->`. Si `AGENTS.md` no existe, lo crea; si existe, actualiza el bloque y conserva el resto del archivo.
6. **Guarda la versión aplicada** en `.claude/general-mobile.version` (o `.cursor/general-mobile.version`), junto con el hash de cada agente y cada skill copiados. Así, en la siguiente ejecución sabe si es una instalación o una actualización y qué has modificado.
7. **Muestra un resumen** de lo que ha cambiado (o "todo estaba ya al día").
8. **Crea la lista global de funcionalidades** `docs/features/features.json` si no existe (ver [Lista global de funcionalidades](#3-lista-global-de-funcionalidades-featuresjson)) y **genera `docs/features/TASKS_GENERAL.md`** con el progreso de cada una.
9. **Comprueba que el proyecto está listo para SDD**, igual que `/sdd_init` (ver [Comprobación antes de empezar](#1-comprobación-antes-de-empezar-sdd_init)), y muestra el resultado. Si es `BLOQUEADO`, `ias sdd` termina con error.

`ias sdd` necesita el `bash` de Git for Windows. Para saltar un paso, define antes la variable de entorno correspondiente a `0`, por ejemplo `$env:MOBIAI_AUTO_INIT = '0'; ias sdd`: `SDD_AGENTS_AUTO_COPY` (agentes), `SDD_SKILLS_AUTO_COPY` (skills), `MOBIAI_AUTO_INIT` (MobiAI) `AGENTS_MD_AUTO_RULES` (`AGENTS.md`) o `SDD_FEATURES_AUTO_INIT` (`features.json` y `TASKS_GENERAL.md`).

### Ventajas de tener las skills en el proyecto

- **Se pueden subir a Git** junto con `.claude/agents` y `AGENTS.md`. Así, quien clone el proyecto tiene las skills SDD aunque no haya instalado el plugin.
- **Se pueden adaptar a cada proyecto**: edita la copia de `.claude/skills/<skill>` y `ias sdd` no la sobrescribirá en las siguientes actualizaciones.

Ten en cuenta que, si el plugin sigue activo, cada skill está **dos veces**: la del proyecto (`spec-driven-development`) y la del plugin (`general-mobile:spec-driven-development`). Son iguales mientras no modifiques la del proyecto.

## Flujo SDD: comprobación, estado de las tareas y agentes

La skill `spec-driven-development` guía cada funcionalidad por cinco etapas con aprobación explícita del usuario: **especificación → plan → tareas → implementación → validación**. La skill solo define las etapas, las aprobaciones y el archivo de estado; lo que se hace en cada etapa está en los agentes.

### 1. Comprobación antes de empezar (`/sdd_init`)

**Se ejecuta automáticamente al final de `ias sdd` (y de `/sdd_mobile`) y al empezar cualquier flujo SDD**, antes de leer código o tocar nada. También puedes lanzarla tú cuando quieras:

```text
/sdd_init
/sdd_init <nombre-de-la-funcionalidad>
```

Ejecuta `skills/spec-driven-development/scripts/sdd-check.sh` (usa la copia del proyecto si existe) y **no modifica nada**. Comprueba:

| Comprobación | Si falla |
|---|---|
| Es un proyecto mobile y un repositorio Git | Aviso |
| Están las referencias de la skill (`GENERIC_RULES.md`, `MOBILE_GUIDELINES.md`, plantillas de spec, plan y `TASKS.json`) | **Error** |
| El proyecto se ha preparado con `ias sdd` | Aviso |
| Están los cuatro agentes SDD | Aviso (sin ellos, el agente principal hace su trabajo) |
| `AGENTS.md` tiene las reglas de `general-mobile` | Aviso |
| El CLI `mobiai` está instalado y MobiAI Brain inicializado (SDD lo necesita) | **Error** |
| MobiAI Brain escaneado y MobiAI Graph inicializado | Aviso |
| Quedan documentos en `ai-docs/` o funcionalidades con `TASKS.md` sin `TASKS.json` | Aviso |
| Cada `docs/features/*/TASKS.json` es JSON válido y tiene los campos obligatorios | **Error** |
| Existe la lista global `docs/features/features.json` | Aviso (`ias sdd` la crea) |
| Si hay un spec general, sus tareas grandes están en `features.json` | Aviso (la skill SDD las crea) |
| `TASKS_GENERAL.md` existe y está al día | Aviso (se regenera con `features.py sync` o con `ias sdd`) |
| `features.json` es válido, tiene todas las carpetas de `docs/features/`, solo hay **una** funcionalidad `in_progress` y las `done` lo están también en su `TASKS.json` | **Error** |

Además, muestra el estado de cada funcionalidad, por ejemplo:

```text
  [OK]    login: useSdd=true, etapa=implementation, aprobaciones: spec=si plan=si impl=si, tareas hechas 1/3, pendientes: T-02 T-03
  [OK]    Lista global de funcionalidades: 4 (1 hechas, 1 en curso, 2 pendientes, 0 bloqueadas)
          En curso: login
          Pendientes, en orden: perfil notificaciones
          Siguiente pendiente: perfil
Resultado: LISTO CON AVISOS (1 avisos).
```

El resultado puede ser:

- **`LISTO`**: todo está correcto.
- **`LISTO CON AVISOS`**: la skill te los cuenta y sigue.
- **`BLOQUEADO`**: hay algún error. La skill se para hasta que lo corrijas, casi siempre ejecutando `ias sdd`.

Para validar `TASKS.json` y `features.json` usa `python` o, si no está, `node`.

### 2. Estado de las tareas: `TASKS.json`

Cada funcionalidad tiene `docs/features/<funcionalidad>/TASKS.json`, que **sustituye a `TASKS.md`**. La skill lo crea en cuanto decide si la tarea usa SDD, a partir de `references/TASKS_TEMPLATE.json`, y lo mantiene al día: es lo que permite retomar el trabajo y saber qué está hecho y qué falta.

```json
{
  "schemaVersion": 1,
  "feature": "login-biometrico",
  "request": "Permitir iniciar sesión con huella",
  "useSdd": true,
  "useSddReason": "Cambia el comportamiento visible del login",
  "stage": "implementation",
  "approvals": { "spec": true, "plan": true, "implementation": true },
  "tasks": [
    { "id": "T-01", "title": "Guardar preferencia de biometría", "status": "done",
      "dependsOn": [], "covers": ["RF-01", "CA-01"],
      "validation": "./gradlew testDebugUnitTest", "result": "12 tests OK" },
    { "id": "T-02", "title": "Pantalla de activación", "status": "pending",
      "dependsOn": ["T-01"], "covers": ["RF-02", "CA-02"],
      "validation": "Test de UI + comprobación en emulador", "result": "" }
  ],
  "updatedAt": "2026-12-09T10:00:00Z"
}
```

| Campo | Qué guarda |
|---|---|
| `useSdd` | **Si se usa SDD para esta tarea.** `true`: flujo completo con aprobaciones. `false`: flujo ligero, solo para cambios que no afectan al comportamiento (erratas, comentarios, formato, documentación). En caso de duda, `true`. |
| `useSddReason` | Por qué se ha decidido. |
| `stage` | Etapa actual: `spec`, `plan`, `tasks`, `implementation`, `validation` o `done`. |
| `approvals` | Si el usuario ha aprobado la spec, el plan y autorizado la implementación. Solo pasan a `true` con aprobación explícita del usuario. |
| `tasks[]` | Cada tarea con su `status`: `pending` (falta), `in_progress`, `done` (hecha y validada) o `blocked`, más las `RF-`/`CA-` que cubre, cómo se valida y el resultado o la evidencia. |

Reglas:

- Solo el agente principal escribe `TASKS.json`. Los agentes le pasan el estado de sus tareas.
- Una tarea solo es `done` si su validación se ha ejecutado y ha pasado.
- Si un cambio marcado como `useSdd: false` resulta afectar al comportamiento, pasa a `true` y empieza por la especificación.

### 3. Lista global de funcionalidades: `features.json`

`TASKS.json` guarda el detalle de **una** funcionalidad. Para ver todas de un vistazo, las hechas y **las que quedan por hacer**, cada proyecto tiene `docs/features/features.json`:

```json
{
  "schemaVersion": 1,
  "features": [
    { "name": "login", "title": "Inicio de sesión", "description": "Entrar con email y contraseña.",
      "status": "in_progress", "sdd": true },
    { "name": "perfil", "title": "Pantalla de perfil", "description": "Ver y editar nombre y foto.",
      "status": "pending", "sdd": true },
    { "name": "pagos", "title": "Pagos", "description": "Suscripción mensual.",
      "status": "blocked", "blockedReason": "Esperando la cuenta de Play Billing", "sdd": true }
  ],
  "updatedAt": "2026-12-11T10:00:00Z"
}
```

| Campo | Qué guarda |
|---|---|
| `name` | Nombre de la carpeta de la funcionalidad en `docs/features/`. |
| `title`, `description` | Qué es, en una línea y en una o dos frases. El detalle va en su `SPEC.md`. |
| `status` | `pending` (por hacer), `in_progress`, `done` o `blocked` (con `blockedReason`). |
| `sdd` | Si sigue el flujo SDD completo. |
| `source` | Opcional. Apartado del spec general del que sale. |
| `generalSpec` (de la lista, no de cada entrada) | Ruta del spec general del que se han sacado las tareas grandes. Si falta y hay spec general, la comprobación avisa. |

Cómo se usa:

- **`ias sdd` la crea** si no existe, con las funcionalidades que ya tienen `TASKS.json`: las que están en `done` como `done` y el resto como `in_progress`.
- **Apuntar funcionalidades para más adelante**: pídele a Claude que las añada como `pending`, o escríbelas tú. El orden de las `pending` es el orden en que se harán.
- **"Haz la siguiente funcionalidad"**: la skill SDD coge la primera `pending` (la comprobación la muestra como `Siguiente pendiente`).
- **La skill la mantiene al día**: pone la funcionalidad en `in_progress` al empezar, en `done` cuando su `TASKS.json` llega a `done` y en `blocked` (con motivo) si no puede seguir.

Reglas, que la comprobación convierte en **error**:

- **Solo una funcionalidad `in_progress` a la vez.** Para empezar otra, la actual tiene que estar `done` o `blocked`.
- Toda carpeta de `docs/features/` con `TASKS.json` tiene que estar en la lista.
- Una funcionalidad solo puede estar `done` en la lista si su `TASKS.json` está en `done`.

#### Tareas grandes a partir del spec general

El spec general es el `SPEC.md` de todo el proyecto, en la raíz o en `docs/`. La primera vez que se usa la skill SDD en el proyecto, el agente lo lee, lo compara con el código y con lo que ya está en la lista, y añade a `features.json` **una entrada por cada tarea grande que falte**. Después te enseña la lista para que la corrijas. Estar en la lista no aprueba nada: cada tarea pasa luego por su propia spec, su plan y sus aprobaciones.

Lo hace el agente, no `ias sdd`, porque hay que entender el spec. Si cambias el spec general, pídele a Claude que actualice las tareas grandes.

#### Progreso general: `TASKS_GENERAL.md`

`docs/features/TASKS_GENERAL.md` muestra todas las tareas grandes y cuánto llevan:

```markdown
# TASKS GENERAL

**Progreso: 1/3 tareas grandes hechas (33%)**

Spec general: [SPEC.md](../../SPEC.md)

## En curso

- [ ] **Lista de comercios** (`commerce-list`): 3/5 tareas (60%), etapa: implementación
  - Spec general: 2. Commerce list

## Pendientes, en orden

- [ ] **Detalle del comercio** (`commerce-detail`)

## Hechas

- [x] **Login** (`login`): 8/8 tareas (100%)
```

**Se genera solo** a partir de `features.json` y de cada `TASKS.json`: no lo edites a mano, porque se sobrescribe. La skill lo regenera cada vez que cambia el estado de una tarea, e `ias sdd` también.

### 4. Etapas y agentes

| Etapa | Agente | Qué produce | Para pasar a la siguiente |
|---|---|---|---|
| 1. Especificación | `requirements-analyst` | `SPEC.md` con requisitos `RF-` y criterios de aceptación `CA-` | Apruebas la spec |
| 2. Plan técnico | `android-architect` | `PLAN.md` y un borrador de las tareas | Apruebas el plan |
| 3. Tareas | Agente principal | `tasks[]` en `TASKS.json` | Autorizas la implementación |
| 4. Implementación | `android-developer` | Código y tests, tarea a tarea (TDD) | Todas las tareas hechas o bloqueadas con motivo |
| 5. Validación | `code-reviewer` + `mobiai-mobile-verification` | Revisión, comprobaciones y evidencias | Todos los `CA` verificados |

La skill se ha simplificado y lo que antes estaba en ella sobre cada etapa ahora está en su agente:

- **`requirements-analyst`**: cómo rellenar la plantilla de la spec, el formato de `RF-`/`CA-` y las consideraciones mobile que debe revisar. No inventa requisitos: lo que falta lo convierte en preguntas para ti.
- **`android-architect`**: verificar el contexto técnico antes de proponer, qué skills usar (`mobiai-android-architecture`, `mobiai-graph`, Compose…) y trazar cada decisión a un `RF`/`CA`. También prepara el borrador de las tareas para `TASKS.json`.
- **`android-developer`**: comprueba que la implementación está autorizada antes de tocar código. Trabaja con TDD, sigue las reglas de testing del proyecto, nunca debilita un test para que pase e informa del estado de cada tarea con evidencias.
- **`code-reviewer`**: además del código, **revisa los tests**, porque asume lo que hacía `test-reviewer`. Comprueba que cada `CA` tiene un test o una comprobación documentada y saca una tabla de cobertura de criterios de aceptación.

El agente `test-reviewer` se ha eliminado: su trabajo lo hace ahora `code-reviewer`. Los agentes están en `plugins/general-mobile/agents/` y hay una copia idéntica en `plugins/android/agents/`; si cambias unos, cambia también los otros.
