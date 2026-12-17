# IA-SKILLS: harness SDD para proyectos mobile

> Un *harness* es todo lo que rodea al agente de IA para que trabaje bien en un proyecto: reglas, skills, agentes especializados, documentos de estado y comprobaciones automáticas.
> Este repositorio es el harness para proyectos mobile (Android, KMP, iOS, Flutter y React Native) con Claude Code o Cursor. Cada funcionalidad se hace con **SDD** (*Spec-Driven Development*): primero se especifica y se planifica, tú lo apruebas, y después se implementa y se valida.

## Cómo funciona el harness

| Pieza | Qué es | Dónde está en tu proyecto |
|---|---|---|
| **Reglas** | Cómo debe trabajar el agente en cualquier proyecto mobile. | `AGENTS.md` (bloque `general-mobile`) |
| **Skills** | Instrucciones para cada tipo de tarea: SDD, TDD, debugging, crashes, PRs, Compose… | `.claude/skills/` y los plugins |
| **Agentes SDD** | Uno por etapa: `requirements-analyst`, `android-architect`, `android-developer` y `code-reviewer`. | `.claude/agents/` |
| **Lista de funcionalidades** | Todas las funcionalidades del proyecto: hechas, en curso, bloqueadas y pendientes. Solo una en curso a la vez. | `docs/features/features.json` |
| **Progreso general** | Las tareas grandes del proyecto, sacadas del spec general (`SPEC.md` de la raíz), y cuánto lleva cada una. Se genera solo. | `docs/features/TASKS_GENERAL.md` |
| **Documentos de cada funcionalidad** | Qué se pide (`SPEC.md`), cómo se hace (`PLAN.md`) y el estado de sus tareas (`TASKS.json`). | `docs/features/<funcionalidad>/` |
| **Memoria del proyecto** | MobiAI Brain (decisiones, workarounds, bugs resueltos) y MobiAI Graph (quién usa qué). | `.mobiai/` |
| **Comprobación** | Antes de empezar, verifica que todo lo anterior está en orden y muestra el estado. | Se ejecuta sola (`ias sdd`, skill SDD) |

Tú usas dos comandos de terminal: **`ias sdd`** prepara el proyecto con todo lo anterior y **`ias plugins`** instala los plugins de Claude Code.

## Cómo se hace una funcionalidad

Pídele a Claude, por ejemplo, *«haz la siguiente funcionalidad pendiente»* o *«quiero añadir login con huella»*. La skill `spec-driven-development` guía el trabajo:

```text
 Comprobación ─► 1. Spec ─► 2. Plan ─► 3. Tareas ─► 4. Implementación ─► 5. Validación ─► done
                    │          │           │
                 apruebas   apruebas   autorizas
```

| Etapa | Quién | Qué produce | Para pasar a la siguiente |
|---|---|---|---|
| Comprobación | Script `sdd-check.sh` | Estado del proyecto y de las funcionalidades | Que no haya errores |
| 1. Especificación | `requirements-analyst` | `SPEC.md` con requisitos (`RF-`) y criterios de aceptación (`CA-`) | **Tú apruebas la spec** |
| 2. Plan técnico | `android-architect` | `PLAN.md` y un borrador de las tareas | **Tú apruebas el plan** |
| 3. Tareas | Agente principal | Lista de tareas en `TASKS.json` | **Tú autorizas la implementación** |
| 4. Implementación | `android-developer` | Código y tests, tarea a tarea, con TDD | Todas las tareas hechas o bloqueadas con motivo |
| 5. Validación | `code-reviewer` | Revisión del código y los tests, con evidencias | Todos los `CA` verificados |

Durante todo el proceso, el agente mantiene al día `TASKS.json` (etapa, aprobaciones y estado de cada tarea) y `features.json` (en curso, hecha o bloqueada), y regenera `TASKS_GENERAL.md` con el progreso de todo el proyecto. Por eso puedes cerrar la sesión y retomar el trabajo donde lo dejaste.

Los cambios que no afectan al comportamiento (erratas, comentarios, formato) siguen un flujo ligero, sin spec ni plan.

## Instalar el harness (una vez por equipo)

1. Instala MobiAI:

   ```powershell
   iwr -useb https://mobiai.dev/install.ps1 | iex
   ```

2. Clona este repositorio en `~\.ias`:

   ```powershell
   git clone https://github.com/martajimpac/skills.git $HOME\.ias
   ```

3. Instala el CLI `ias` con `IAS-instalador-git-staged-seguro/Install-IAS.cmd`.
4. Comprueba que funciona: `ias help` muestra los comandos y `ias status`, que las rutas son válidas.
5. Añade el marketplace de plugins a Claude Code. Dentro de `claude`:

   ```text
   /plugin marketplace add martajimpac/skills
   ```

   Si se te olvida, `ias plugins` lo añade solo la primera vez que lo ejecutes.

Necesitas también Git for Windows (su `bash`), Python o Node y Claude Code. Más detalles en [docs/ias.md](docs/ias.md).

## Preparar un proyecto (una vez por proyecto)

En una terminal, desde la carpeta del proyecto:

1. **Prepara el proyecto para SDD:**

   ```powershell
   ias sdd
   ```

   Copia las skills de `general-mobile` y los agentes SDD a `.claude/`, añade las reglas a `AGENTS.md`, inicializa MobiAI Brain y Graph y crea `docs/features/features.json` y `docs/features/TASKS_GENERAL.md`. Al terminar, ejecuta la comprobación: si dice `LISTO` o `LISTO CON AVISOS`, sigue; si dice `BLOQUEADO`, corrige los `[ERROR]` y repite.

2. **Instala los plugins del proyecto:**

   ```powershell
   ias plugins
   ```

   Pulsa la letra del tipo de proyecto (`A` Android, `V` Android vídeo, `K` KMP, `I` iOS, `F` Flutter, `R` React Native), Enter y confirma. Qué incluye cada plugin: [docs/plugins.md](docs/plugins.md).

3. **Reinicia Claude Code** en el proyecto.
4. **Sube a Git** `.claude/`, `AGENTS.md` y `docs/features/`, para que quien clone el proyecto tenga lo mismo.

Para Cursor: `ias sdd --cursor` y marca los plugins en **Customize → Marketplace**.

## Mantenerlo al día

| Cuándo | Qué ejecutar |
|---|---|
| Para traer las Skills nuevas de MobiAI y publicar los cambios del repositorio | `ias update` en `~\.ias` |
| Después de actualizar (o de `git pull` en `~\.ias`), en cada proyecto | `ias sdd` |
| Para actualizar los plugins en Claude Code | `/plugin marketplace update ia-skills` y `/plugin update <plugin>@ia-skills` |

`ias sdd` se puede repetir siempre que quieras: no cambia lo que ya está al día ni sobrescribe las skills y agentes que hayas modificado a mano en el proyecto.

## Más documentación

| Documento | Contenido |
|---|---|
| [docs/sdd.md](docs/sdd.md) | El flujo SDD en detalle: qué hace `ias sdd` paso a paso, la comprobación, `TASKS.json`, `features.json`, `TASKS_GENERAL.md` y los agentes. |
| [docs/plugins.md](docs/plugins.md) | Para qué sirve cada plugin, cuáles instalar según el proyecto, `ias plugins` y la instalación manual en Claude Code y Cursor. |
| [docs/ias.md](docs/ias.md) | El CLI `ias`: instalación, `ias update`, Skills ignoradas y modificadas y cómo publicar cambios. |
| [docs/mcp.md](docs/mcp.md) | Servidores MCP externos útiles: Figma, Supabase y AWS. |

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

Se instalan con `ias plugins` desde la carpeta del proyecto. Si prefieres instalarlos a mano en Claude Code, mira [docs/plugins.md](docs/plugins.md#instalar-los-plugins-a-mano).

### Mantenimiento automático con IAS

Ejecuta `ias update` para actualizar MobiAI, sincronizar las Skills existentes, importar Skills nuevas, sincronizar la estructura completa de los plugins locales (incluidos agentes, comandos, hooks, scripts y recursos), crear los manifiestos `plugin.json` que falten, registrar los plugins en `marketplace.json`, actualizar esta sección del README, incrementar las versiones PATCH modificadas y publicar los cambios mediante Git.

`config.json` es configuración local y no se publica. Usa `ignoredSkills` para excluir Skills y `modifiedSkills` para proteger Skills personalizadas: cuando cambie su fuente, IAS te preguntará si quieres aplicar la actualización o conservar tu versión local. Puedes indicar `plugin/skill` o solo el nombre de la Skill. IAS limita el commit a los plugins, el marketplace, este README y los archivos de código IAS gestionados; no incluye configuraciones personales.

