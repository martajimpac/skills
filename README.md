## Estructura

```text
.
├── .claude-plugin/
│   └── marketplace.json
├── plugins/
├── general-mobile/
│   ├── .claude-plugin/plugin.json
│   ├── skills/
│   ├── agents/
│   ├── commands/
│   └── scripts/
├── android/
│   ├── .claude-plugin/plugin.json
│   ├── skills/
│   ├── agents/
├── android-ai/
│   ├── .claude-plugin/plugin.json
│   ├── skills/
├── android-migration/
│   ├── .claude-plugin/plugin.json
│   ├── skills/
├── android-play/
│   ├── .claude-plugin/plugin.json
│   ├── skills/
├── android-video/
│   ├── .claude-plugin/plugin.json
│   ├── skills/
├── android-wear-xr/
│   ├── .claude-plugin/plugin.json
│   ├── skills/
├── flutter/
│   ├── .claude-plugin/plugin.json
│   ├── skills/
├── ios/
│   ├── .claude-plugin/plugin.json
│   ├── skills/
└── kmp/
    ├── .claude-plugin/plugin.json
    ├── skills/
```

# Guía de uso: IAS + Plugins IA-SKILLS

IAS mantiene actualizadas las Skills de los plugins locales. Los plugins se instalan y actualizan desde el marketplace de IA-SKILLS en Claude Code o Cursor.

## 1. Cómo instalar por primera vez

1. Instala MobiAI:

```powershell
iwr -useb https://mobiai.dev/install.ps1 | iex
```

2. Clona el repositorio IA-SKILLS en `~\.ias` (el instalador busca los plugins en `~\.ias\plugins`).
3. Instala IAS ejecutando `IAS-instalador-git-staged-seguro/Install-IAS.cmd`.
4. Comprueba la instalación:

```powershell
ias status
ias help
```

Comprueba que:

- `ias help` muestra los comandos disponibles.
- `ias status` muestra las rutas configuradas y que son válidas.
- `ias update` actualiza MobiAI y sincroniza las Skills sin errores.

Si todo funciona correctamente, IAS detectará las Skills nuevas de MobiAI, mostrará su carpeta de origen y permitirá seleccionar el plugin de destino o ignorarlas.

## 2. Cómo actualizar las Skills de los plugins

Ejecuta:

```powershell
ias update
```

IAS:

- Actualiza MobiAI.
- Sincroniza las Skills existentes.
- Detecta nuevas Skills del catálogo MobiAI y muestra su carpeta de origen.
- Pregunta a qué plugin añadirlas.
- Importa Skills manuales desde `~\.ias\incoming-skills\`.
- Respeta `ignoredSkills` y `modifiedSkills` de `config.json` (ver más abajo).
- Detecta cambios y actualiza las versiones de los plugins modificados en los manifiestos y catálogos (`marketplace.json`) de Claude Code y Cursor.
- Hace commit y push automáticamente, pero solo de `plugins/` y los dos catálogos. El resto de cambios (README, instalador, `bin/`…) hay que publicarlos a mano.

### Skills ignoradas y Skills modificadas

En `~\.ias\config.json` puedes indicar qué Skills no debe actualizar IAS automáticamente:

- **`ignoredSkills`**: IAS deja de ocuparse de esas Skills. No las sincroniza ni las importa, y tampoco avisa si cambian.
- **`modifiedSkills`**: para Skills que has personalizado a mano. IAS sigue vigilándolas, pero nunca sobrescribe tus cambios sin preguntarte.

```json
{
  "ignoredSkills": [],
  "modifiedSkills": [
    "android/jetpack-compose-performance",
    "general-mobile/mobiai-analyze-crash"
  ]
}
```

Cada entrada puede ser `plugin/skill` o solo el nombre de la Skill.

Cómo funciona `modifiedSkills` en cada `ias update`:

1. **La primera vez** que IAS encuentra la Skill en la lista, registra el estado actual de su fuente en MobiAI y conserva tu copia.
2. **Si la fuente no ha cambiado**, conserva tu copia sin preguntar.
3. **Si la fuente ha cambiado**, te pregunta qué hacer:
   - **[A] Aplicar**: sustituye tu copia por la versión nueva de la fuente y quita la Skill de `modifiedSkills`. Tus cambios locales se pierden; vuelve a añadirla a la lista si la personalizas otra vez.
   - **[M] Mantener**: conserva tu copia. IAS te volverá a avisar cuando la fuente cambie de nuevo.

## 3. Cómo instalar y actualizar plugins en un repositorio nuevo

### Resumen: qué hacer en cada proyecto nuevo

Haz estos pasos **una vez en cada proyecto**, en una terminal y desde la carpeta del proyecto:

1. **Prepara el proyecto para SDD:**

   ```powershell
   ias sdd
   ```

   Copia al proyecto los agentes SDD (`.claude/agents/`) y las skills de `general-mobile` (`.claude/skills/`), añade las reglas a `AGENTS.md` e inicializa MobiAI Brain y Graph. El escaneo puede tardar unos minutos. No hace falta abrir Claude Code ni tener instalado ningún plugin: usa `general-mobile` de tu copia local de IA-SKILLS (`~\.ias\plugins`).

   Al terminar, **comprueba automáticamente que el proyecto está listo para SDD** (lo mismo que `/sdd_init`). Si el resultado es `LISTO` o `LISTO CON AVISOS`, sigue con el paso 2. Si es `BLOQUEADO`, corrige los `[ERROR]` (normalmente, instalar el CLI `mobiai`) y vuelve a ejecutar `ias sdd`.

2. **Instala los plugins:**

   ```powershell
   ias plugins
   ```

   Pulsa la letra del tipo de proyecto (`A` Android, `V` Android vídeo, `K` KMP, `I` iOS, `F` Flutter, `R` React Native). Si hace falta, marca o desmarca plugins sueltos con Espacio. Después pulsa Enter y confirma. `general-mobile` siempre va marcado.

3. **Reinicia Claude Code** en el proyecto.

4. **Sube los cambios a Git**: `.claude/` (agentes, skills y `settings.json`) y `AGENTS.md`. Así, quien clone el proyecto tendrá lo mismo.

**Cuando se actualice IA-SKILLS** (después de `ias update`, o de `git pull` en `~\.ias` si trabajas en otro equipo), en cada proyecto:

```powershell
ias sdd
```

Y en Claude Code, para actualizar los plugins:

```text
/plugin marketplace update ia-skills
/plugin update general-mobile@ia-skills
```

> `ias update` no se ejecuta por proyecto: actualiza las Skills del repositorio de plugins (`~\.ias`), no tu proyecto.
>
> `ias sdd` se puede ejecutar todas las veces que quieras: si ya está todo al día, no cambia nada, y no sobrescribe los agentes ni las skills que hayas modificado a mano.
>
> Opciones: `ias sdd <ruta>` prepara otro proyecto en lugar de la carpeta actual; `ias sdd --cursor` prepara el proyecto para Cursor (`.cursor/agents`, `.cursor/skills`).

### Qué plugins instalar

La forma más fácil es ejecutar `ias plugins` en la carpeta del proyecto y marcar los plugins o el grupo que necesitas (ver [Elegir los plugins con `ias plugins`](#elegir-los-plugins-con-ias-plugins-recomendado)).

Si es una aplicación móvil, instala siempre primero `general-mobile` y después los plugins específicos del proyecto:

| Proyecto | Plugins |
|---|---|
| Android | `general-mobile`, `android` |
| Android vídeo | `general-mobile`, `android`, `android-video` |
| Kotlin Multiplatform | `general-mobile`, `android`, `kmp`, `ios` |
| iOS | `general-mobile`, `ios` |
| Flutter | `general-mobile`, `flutter` |
| React Native | `general-mobile` |

`android` incluye lo básico de Compose, seguridad, rendimiento, CameraX, widgets con Glance, credenciales y verificación de email. Añade solo los plugins especializados que necesites:

| Plugin | Cuándo instalarlo |
|---|---|
| `android-play` | Engage SDK, políticas de Google Play o Play Billing |
| `android-migration` | Migración a AGP 9 o de XML a Compose |
| `android-ai` | IA en el dispositivo |
| `android-wear-xr` | Relojes y gafas |

> Desde `android` 2.0.0, las skills de estos plugins ya no están en `android`. Si las usabas, instala el plugin correspondiente, por ejemplo: `/plugin install android-play@ia-skills`.

### Para qué sirve cada plugin

#### `general-mobile` — base para cualquier proyecto mobile

Define **cómo se trabaja**, sea cual sea la plataforma. Instálalo siempre.

- **Flujo SDD** (`spec-driven-development`): guía cada funcionalidad nueva por especificación, plan técnico, aprobación, implementación y validación. Usa los agentes `requirements-analyst`, `android-architect`, `android-developer` y `code-reviewer`. Antes de empezar comprueba que el proyecto está listo (lo mismo que `/sdd_init`). Guarda los documentos de cada funcionalidad (`SPEC.md`, `PLAN.md` y el estado de las tareas en `TASKS.json`) en `docs/features/<nombre-de-la-funcionalidad>/` (antes en `ai-docs/`). Ver [Flujo SDD](#flujo-sdd-comprobación-estado-de-las-tareas-y-agentes).
- **Disciplina de desarrollo**: TDD antes de implementar (`mobiai-mobile-tdd`), depuración sistemática antes de proponer un arreglo (`mobiai-mobile-debugging`), verificación con evidencias antes de dar algo por terminado (`mobiai-mobile-verification`) y worktrees para trabajar aislado (`mobiai-mobile-worktrees`).
- **Bugs y crashes**: analizar un crash a partir de un stack trace, log o captura (`mobiai-analyze-crash`), investigar incidencias de Firebase Crashlytics (`mobiai-crashlytics`), reproducir un bug en un dispositivo o emulador (`mobiai-reproduce-bug`) y resolver tickets (`mobiai-fix-issue`).
- **Calidad y entrega**: revisión de código mobile: ciclo de vida, fugas de memoria e hilos (`mobiai-review-code`), escribir tests (`mobiai-write-tests`) y comprobaciones antes de hacer push o abrir un PR (`mobiai-create-pr`).
- **Conocimiento del proyecto**: MobiAI Brain guarda y consulta decisiones, workarounds y bugs resueltos del proyecto (`mobiai-brain`). MobiAI Graph responde preguntas de impacto: quién llama a qué y dónde se usa algo (`mobiai-graph`).
- **React Native** (`mobiai-react-native`): compilar, probar y depurar, además de navegación y gestión de estado.
- **Utilidades**: cómo usar las skills MobiAI (`using-mobiai`), actualizar el CLI `mobiai` (`mobiai-update`), crear skills nuevas (`mobiai-writing-skills`) y previsualizar artifacts (`artifact-emulator`).
- **`ias sdd`** (o el comando `/sdd_mobile`): prepara el proyecto copiando en él los agentes SDD y **todas las skills de `general-mobile`** (ver más abajo).
- **Comando `/sdd_init`**: comprueba que el proyecto está listo para SDD y muestra el estado de cada funcionalidad (ver más abajo).

#### `android` — desarrollo Android moderno

Lo necesario en cualquier app Android con Kotlin y Jetpack Compose. También incluye los agentes SDD.

- **Proyecto y herramientas**: entender la arquitectura y dónde hacer cambios (`mobiai-android-architecture`), Gradle, flavors y errores de build (`mobiai-android-build`), adb, logcat, capturas y emuladores (`mobiai-android-device`) y el CLI `android` (`android-cli`).
- **UI con Compose**: estado y patrones declarativos (`android-jetpack-compose`), rendimiento y recomposiciones (`jetpack-compose-performance`), eventos puntuales como navegación o Snackbars (`one-shot-ui-events`), Styles API (`styles`), pantallas adaptables a tablets y plegables (`adaptive`) y edge-to-edge (`edge-to-edge`).
- **Navegación**: Navigation 3 (`navigation-3`) y gesto atrás predictivo (`navigation-event`).
- **Asincronía**: corrutinas, Flow y StateFlow (`android-kotlin-coroutines`).
- **Testing**: estrategia y configuración de tests (`testing-setup`) y tests unitarios y de UI (`mobiai-android-testing`).
- **Rendimiento**: perfilado y diagnóstico (`android-profiler`) y detección y corrección de ANRs (`anr-audit-and-fix`).
- **Seguridad**: Intents (`android-intent-security`) y permisos y componentes IPC (`android-permissions-security`).
- **Funcionalidades**: cámara con CameraX (`camerax`), widgets con Glance (`glance-canonical-layouts`), restaurar credenciales al cambiar de dispositivo (`restore-credentials`) y obtener un email verificado (`verified-email`).

#### `android-play` — Google Play

- Integrar y depurar Engage SDK (`engage-sdk-integration`).
- Actualizar o migrar Play Billing Library (`play-billing-library-version-upgrade`).
- Auditar el cumplimiento de las políticas de Google Play (`play-policy-insights`).

#### `android-migration` — modernizar proyectos existentes

- Actualizar a Android Gradle Plugin 9 (`agp-9-upgrade`).
- Migrar pantallas de XML/Views a Jetpack Compose (`migrate-xml-views-to-jetpack-compose`).

#### `android-ai` — IA en el dispositivo

- Ejecutar un LLM de texto en el dispositivo con LiteRT-LM (`litert-lm`).
- Inferencia con modelos LiteRT `.tflite` (`litert-runtime`).
- IA generativa con ML Kit GenAI Prompt API (`ml-kit-genai-prompt-api`).

#### `android-video` — vídeo, TV y coche

- Enviar contenido a Google Cast con Media3 (`media3-cast-integration`).
- Migrar apps de Android TV de Leanback a Compose for TV (`leanback-to-compose-tv-migration`).
- Adaptar apps de vídeo, juegos y navegadores a Android Automotive con el coche aparcado (`android-for-cars-parked-apps`).

#### `android-wear-xr` — relojes y gafas

- UI de Wear OS con Compose Material 3 (`wear-compose-m3`).
- Widgets de Wear OS con Glance Wear (`wear-widgets`).
- Apps Android XR proyectadas para gafas con pantalla, con Jetpack Compose Glimmer (`display-glasses-with-jetpack-compose-glimmer`).
- Acceso al hardware de los dispositivos proyectados (`projected-hardware`).

#### `ios` — desarrollo iOS

- Entender la arquitectura del proyecto y dónde hacer cambios (`mobiai-ios-architecture`).
- Schemes, errores de build, CocoaPods y SPM (`mobiai-ios-build`).
- Simulador: simctl, capturas y logs (`mobiai-ios-device`).
- Tests unitarios, de UI y de snapshot (`mobiai-ios-testing`).

#### `kmp` — Kotlin Multiplatform

- Código compartido, `expect`/`actual`, implementaciones por plataforma, compilación y tests (`mobiai-kmp`). Úsalo junto con `android` e `ios`.

#### `flutter` — Flutter

- Compilar, probar y depurar proyectos Flutter/Dart, gestión de estado y estructura del proyecto (`mobiai-flutter`).

### Qué hace `general-mobile` y el comando `ias sdd`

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

#### Cómo usarlo

En una terminal, desde la carpeta del proyecto mobile (Android/KMP, iOS, Flutter o React Native), ejecuta:

```powershell
ias sdd
```

Ejecútalo:

- **Una vez en cada proyecto nuevo**, antes de `ias plugins`.
- **De nuevo cada vez que se actualice IA-SKILLS**, para que el proyecto reciba los agentes, las skills y las reglas nuevos.

Puedes ejecutarlo todas las veces que quieras: si ya está todo al día, no cambia nada.

Si no tienes IAS (por ejemplo, en Cursor o en un equipo sin IAS), instala `general-mobile` y ejecuta `/sdd_mobile` en el chat del proyecto: hace lo mismo. En Claude Code puede aparecer como `/general-mobile:sdd_mobile`.

#### Qué hace, paso a paso

1. **Comprueba que es un proyecto mobile**: busca `settings.gradle(.kts)` (Android/KMP), `*.xcodeproj`, `*.xcworkspace` o `Package.swift` (iOS), `pubspec.yaml` (Flutter) o `react-native` en `package.json` (React Native). Si no encuentra ninguno, avisa y no hace nada.
2. **Copia los agentes SDD** a `.claude/agents` (o `.cursor/agents` con `--cursor`):
   - Si no existen, los copia.
   - Si existen y no los has tocado desde la última copia, los actualiza.
   - Si los has modificado a mano, **no los sobrescribe** y te lo indica.
3. **Copia todas las skills de `general-mobile`** (las de la lista de arriba, cada una con su carpeta completa: `SKILL.md`, `references/`, `scripts/`…) a `.claude/skills/<skill>` (o `.cursor/skills/<skill>`), con las mismas reglas que los agentes:
   - Si no existen, las copia.
   - Si existen y no las has tocado desde la última copia, las actualiza.
   - Si las has modificado a mano, o ya había en el proyecto una skill con ese nombre, **no las sobrescribe** y te lo indica.
4. **Inicializa MobiAI**, si el CLI `mobiai` está instalado: `mobiai brain init`, `mobiai brain scan` y `mobiai graph init`. Solo ejecuta los pasos que falten; nunca reinicializa lo que ya existe. `brain scan` puede tardar unos minutos.
5. **Pone las reglas de `RULES.md` al principio de `AGENTS.md`**, entre los marcadores `<!-- general-mobile:rules:begin -->` y `<!-- general-mobile:rules:end -->`. Si `AGENTS.md` no existe, lo crea; si existe, actualiza el bloque y conserva el resto del archivo.
6. **Guarda la versión aplicada** en `.claude/general-mobile.version` (o `.cursor/general-mobile.version`), junto con el hash de cada agente y cada skill copiados. Así, en la siguiente ejecución sabe si es una instalación o una actualización y qué has modificado.
7. **Muestra un resumen** de lo que ha cambiado (o "todo estaba ya al día").
8. **Comprueba que el proyecto está listo para SDD**, igual que `/sdd_init` (ver [Comprobación antes de empezar](#1-comprobación-antes-de-empezar-sdd_init)), y muestra el resultado. Si es `BLOQUEADO`, `ias sdd` termina con error.

`ias sdd` necesita el `bash` de Git for Windows. Para saltar un paso, define antes la variable de entorno correspondiente a `0`, por ejemplo `$env:MOBIAI_AUTO_INIT = '0'; ias sdd`: `SDD_AGENTS_AUTO_COPY` (agentes), `SDD_SKILLS_AUTO_COPY` (skills), `MOBIAI_AUTO_INIT` (MobiAI) o `AGENTS_MD_AUTO_RULES` (`AGENTS.md`).

#### Ventajas de tener las skills en el proyecto

- **Se pueden subir a Git** junto con `.claude/agents` y `AGENTS.md`. Así, quien clone el proyecto tiene las skills SDD aunque no haya instalado el plugin.
- **Se pueden adaptar a cada proyecto**: edita la copia de `.claude/skills/<skill>` y `ias sdd` no la sobrescribirá en las siguientes actualizaciones.

Ten en cuenta que, si el plugin sigue activo, cada skill está **dos veces**: la del proyecto (`spec-driven-development`) y la del plugin (`general-mobile:spec-driven-development`). Son iguales mientras no modifiques la del proyecto.

### Flujo SDD: comprobación, estado de las tareas y agentes

La skill `spec-driven-development` guía cada funcionalidad por cinco etapas con aprobación explícita del usuario: **especificación → plan → tareas → implementación → validación**. La skill solo define las etapas, las aprobaciones y el archivo de estado; lo que se hace en cada etapa está en los agentes.

#### 1. Comprobación antes de empezar (`/sdd_init`)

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

Además, muestra el estado de cada funcionalidad, por ejemplo:

```text
  [OK]    login: useSdd=true, etapa=implementation, aprobaciones: spec=si plan=si impl=si, tareas hechas 1/3, pendientes: T-02 T-03
Resultado: LISTO CON AVISOS (1 avisos).
```

El resultado puede ser:

- **`LISTO`**: todo está correcto.
- **`LISTO CON AVISOS`**: la skill te los cuenta y sigue.
- **`BLOQUEADO`**: hay algún error. La skill se para hasta que lo corrijas, casi siempre ejecutando `ias sdd`.

Para validar `TASKS.json` usa `python` o, si no está, `node`.

#### 2. Estado de las tareas: `TASKS.json`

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

#### 3. Etapas y agentes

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

#### Publicar cambios en `general-mobile`

Claude Code y Cursor solo actualizan un plugin si cambia su versión. Después de modificar algo en `plugins/general-mobile/` (por ejemplo, el comando), ejecuta `ias update`: detecta el cambio, sube la versión PATCH en los manifiestos y en los dos `marketplace.json` y lo publica. Después, en cada equipo: `/plugin marketplace update ia-skills`, `/plugin update general-mobile@ia-skills` y `ias sdd` en el proyecto.

### Elegir los plugins con `ias plugins` (recomendado)

Desde la carpeta del proyecto mobile, ejecuta:

```powershell
ias plugins
```

Aparece la lista de plugins de `ia-skills`, con los que ya están instalados en el proyecto marcados:

```text
> [x] general-mobile    (obligatorio)
  [x] android           (instalado)
  [ ] android-ai
  [ ] android-migration
  ...
Grupos (sustituyen la selección): [A] Android  [V] Android vídeo  [K] KMP  [I] iOS  [F] Flutter  [R] React Native
```

- **Flechas arriba/abajo**: moverse por la lista (debajo del plugin señalado se ve su descripción).
- **Espacio**: marcar o desmarcar un plugin.
- **Letra de un grupo** (`A`, `V`, `K`, `I`, `F`, `R`): marca de golpe los plugins de ese tipo de proyecto (los de la tabla de arriba) y desmarca el resto. Después puedes añadir o quitar plugins sueltos con Espacio.
- **Enter**: muestra los cambios (qué se instala y qué se desinstala) y pide confirmación antes de aplicarlos.
- **Esc**: sale sin cambiar nada.

**`general-mobile` es obligatorio**: siempre está marcado y no se puede desmarcar. Si no estaba instalado, se instala.

El comando:

1. Añade el marketplace `ia-skills` si falta y actualiza el catálogo, para ofrecer los plugins publicados.
2. Lee qué plugins de `ia-skills` hay ya instalados en ese proyecto.
3. Instala los marcados que faltan y desinstala los desmarcados, con `claude plugin install` / `claude plugin uninstall`.

Al terminar, reinicia Claude Code. Si aún no has preparado el proyecto, ejecuta antes `ias sdd`.

Opciones:

| Opción | Qué hace |
|---|---|
| `ias plugins <ruta>` | Usa otro proyecto en lugar de la carpeta actual. |
| `--scope project` | (Por defecto) instala en el proyecto, compartido por Git en `.claude/settings.json`. |
| `--scope local` | Instala en el proyecto solo para ti. |
| `--scope user` | Instala para tu usuario, en todos los proyectos. |
| `--dry-run` | Muestra los cambios sin aplicarlos. |
| `-y` | No pide confirmación antes de aplicar. |

Si la entrada no es un teclado (por ejemplo, en un script), en lugar de la lista interactiva pide los números de los plugins separados por comas, o la letra de un grupo: `"K" | ias plugins --dry-run`.

`ias plugins` solo gestiona Claude Code. En Cursor, marca los mismos plugins en **Customize → Marketplace**.

### Instalar en Claude Code

Si prefieres hacerlo a mano en lugar de con `ias plugins`:

```text
/plugin marketplace add martajimpac/skills  #SOLO LA PRIMERA VEZ
/plugin install general-mobile@ia-skills
/plugin install android@ia-skills
```

Antes o después, prepara cada proyecto mobile desde una terminal en su carpeta:

```powershell
ias sdd
```

Para añadir un plugin opcional, usa el mismo comando con su nombre:

```text
/plugin install android-play@ia-skills
```

Actualizar:

```text
/plugin marketplace update ia-skills
/plugin update general-mobile@ia-skills
/plugin update android@ia-skills
```

Actualiza también los plugins opcionales que tengas instalados y, si se ha actualizado `general-mobile`, ejecuta de nuevo `ias sdd` en el proyecto.

| Comando | Descripción |
|---|---|
| `/plugin marketplace add <repositorio>` | Añade el marketplace |
| `/plugin marketplace update ia-skills` | Actualiza el catálogo |
| `/plugin install <plugin>@ia-skills` | Instala un plugin |
| `/plugin update <plugin>@ia-skills` | Actualiza un plugin |
| `/plugin` | Abre el gestor de plugins |
| `ias sdd` (terminal) | Prepara el proyecto mobile con `general-mobile` y comprueba que está listo para SDD |
| `/sdd_mobile` | Lo mismo que `ias sdd`, desde el chat (sin IAS) |
| `/sdd_init` | Comprueba que el proyecto está listo para SDD y muestra el estado de las funcionalidades |

### Instalar en Cursor

Instala y actualiza los plugins desde **Customize → Marketplace**.
Busca `ia-skills` y selecciona los plugins necesarios para el proyecto.
Prepara el proyecto con `ias sdd --cursor` en una terminal (o `/sdd_mobile` en el chat), y de nuevo cada vez que actualices `general-mobile`.

## 4. Cómo instalar plugins externos que pueden ser útiles

### Figma
```bash
claude mcp add --transport http figma -s user https://mcp.figma.com/mcp
```

### Supabase
```bash
# Todos tus proyectos
claude mcp add --transport http supabase -s user https://mcp.supabase.com/mcp

# Solo un proyecto específico (recomendado en repos)
claude mcp add --transport http supabase -s project "https://mcp.supabase.com/mcp?project_ref=<project-ref>"
```

### AWS (requiere uvx)
```bash
# Core y documentación
claude mcp add aws-core -s user -- uvx awslabs.core-mcp-server@latest
claude mcp add aws-docs -s user -- uvx awslabs.aws-documentation-mcp-server@latest

# Específicos (opcional)
claude mcp add aws-cdk -s user -- uvx awslabs.cdk-mcp-server@latest
claude mcp add aws-serverless -s user -- uvx awslabs.aws-serverless-mcp-server@latest
```

### Gestión rápida

- Autenticar (Figma/Supabase): ejecuta `/mcp` dentro de `claude`.
- Ver instalados: `claude mcp list`
- Eliminar: `claude mcp remove <nombre> -s <ámbito>`

Elige el ámbito con `-s`:

- `user`: para ti, en todos los proyectos.
- `project`: compartido con el proyecto a través de Git.
- `local`: solo para ti, en el proyecto actual.


## Plugins

| Plugin | Skills | Agentes | Descripción |
|---|---:|---:|---|
| `general-mobile` | 19 | 4 | Base común multiplataforma, flujo SDD y agentes de desarrollo móvil.<br><sub>artifact-emulator, mobiai-analyze-crash, mobiai-brain, mobiai-crashlytics, mobiai-create-pr, mobiai-fix-issue, mobiai-graph, mobiai-mobile-debugging, mobiai-mobile-tdd, mobiai-mobile-verification, mobiai-mobile-worktrees, mobiai-react-native, mobiai-reproduce-bug, mobiai-review-code, mobiai-update, mobiai-write-tests, mobiai-writing-skills, spec-driven-development, using-mobiai</sub> |
| `android` | 23 | 4 | Desarrollo Android moderno con Kotlin, Jetpack Compose, navegación, arquitectura y testing.<br><sub>adaptive, android-cli, android-intent-security, android-jetpack-compose, android-kotlin-coroutines, android-permissions-security, android-profiler, anr-audit-and-fix, camerax, edge-to-edge, glance-canonical-layouts, jetpack-compose-performance, mobiai-android-architecture, mobiai-android-build, mobiai-android-device, mobiai-android-testing, navigation-3, navigation-event, one-shot-ui-events, restore-credentials, styles, testing-setup, verified-email</sub> |
| `android-ai` | 3 | 0 | IA generativa y modelos on-device en Android: LiteRT y ML Kit GenAI.<br><sub>litert-lm, litert-runtime, ml-kit-genai-prompt-api</sub> |
| `android-migration` | 2 | 0 | Modernización de proyectos Android existentes y migraciones de AGP y Views a Compose.<br><sub>agp-9-upgrade, migrate-xml-views-to-jetpack-compose</sub> |
| `android-play` | 3 | 0 | Integraciones, políticas, engagement y facturación de Google Play.<br><sub>engage-sdk-integration, play-billing-library-version-upgrade, play-policy-insights</sub> |
| `android-video` | 3 | 0 | Experiencias de vídeo para Android, Media3, Android TV y Automotive.<br><sub>android-for-cars-parked-apps, leanback-to-compose-tv-migration, media3-cast-integration</sub> |
| `android-wear-xr` | 4 | 0 | Desarrollo para Wear OS, dispositivos XR, hardware proyectado y gafas inteligentes.<br><sub>display-glasses-with-jetpack-compose-glimmer, projected-hardware, wear-compose-m3, wear-widgets</sub> |
| `flutter` | 1 | 0 | Desarrollo multiplataforma con Flutter.<br><sub>mobiai-flutter</sub> |
| `ios` | 4 | 0 | Arquitectura, build, dispositivos y testing para iOS.<br><sub>mobiai-ios-architecture, mobiai-ios-build, mobiai-ios-device, mobiai-ios-testing</sub> |
| `kmp` | 1 | 0 | Desarrollo Kotlin Multiplatform.<br><sub>mobiai-kmp</sub> |

### Instalación de plugins

Añade el marketplace una sola vez:

```text
/plugin marketplace add martajimpac/skills
```

Instala los plugins que necesites:

```text
/plugin install general-mobile@ia-skills
/plugin install android@ia-skills
/plugin install android-ai@ia-skills
/plugin install android-migration@ia-skills
/plugin install android-play@ia-skills
/plugin install android-video@ia-skills
/plugin install android-wear-xr@ia-skills
/plugin install flutter@ia-skills
/plugin install ios@ia-skills
/plugin install kmp@ia-skills
```

### Mantenimiento automático con IAS

Ejecuta `ias update` para actualizar MobiAI, sincronizar las Skills existentes, importar Skills nuevas, sincronizar la estructura completa de los plugins locales (incluidos agentes, comandos, hooks, scripts y recursos), crear los manifiestos `plugin.json` que falten, registrar los plugins en `marketplace.json`, actualizar esta sección del README, incrementar las versiones PATCH modificadas y publicar los cambios mediante Git.

`config.json` es configuración local y no se publica. Usa `ignoredSkills` para excluir Skills y `modifiedSkills` para proteger Skills personalizadas: cuando cambie su fuente, IAS te preguntará si quieres aplicar la actualización o conservar tu versión local. Puedes indicar `plugin/skill` o solo el nombre de la Skill. IAS limita el commit a los plugins, el marketplace, este README y los archivos de código IAS gestionados; no incluye configuraciones personales.

