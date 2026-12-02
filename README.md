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

- **Flujo SDD** (`spec-driven-development`): guía cada funcionalidad nueva por especificación, plan técnico, aprobación, implementación y validación. Usa los agentes `requirements-analyst`, `android-architect`, `android-developer`, `code-reviewer` y `test-reviewer`.
- **Disciplina de desarrollo**: TDD antes de implementar (`mobiai-mobile-tdd`), depuración sistemática antes de proponer un arreglo (`mobiai-mobile-debugging`), verificación con evidencias antes de dar algo por terminado (`mobiai-mobile-verification`) y worktrees para trabajar aislado (`mobiai-mobile-worktrees`).
- **Bugs y crashes**: analizar un crash a partir de un stack trace, log o captura (`mobiai-analyze-crash`), investigar incidencias de Firebase Crashlytics (`mobiai-crashlytics`), reproducir un bug en un dispositivo o emulador (`mobiai-reproduce-bug`) y resolver tickets (`mobiai-fix-issue`).
- **Calidad y entrega**: revisión de código mobile: ciclo de vida, fugas de memoria e hilos (`mobiai-review-code`), escribir tests (`mobiai-write-tests`) y comprobaciones antes de hacer push o abrir un PR (`mobiai-create-pr`).
- **Conocimiento del proyecto**: MobiAI Brain guarda y consulta decisiones, workarounds y bugs resueltos del proyecto (`mobiai-brain`). MobiAI Graph responde preguntas de impacto: quién llama a qué y dónde se usa algo (`mobiai-graph`).
- **React Native** (`mobiai-react-native`): compilar, probar y depurar, además de navegación y gestión de estado.
- **Utilidades**: cómo usar las skills MobiAI (`using-mobiai`), actualizar el CLI `mobiai` (`mobiai-update`), crear skills nuevas (`mobiai-writing-skills`) y previsualizar artifacts (`artifact-emulator`).
- **Comando `/mobile-init`**: prepara el proyecto (ver la sección siguiente).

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

### Qué hace `general-mobile`

Incluye las skills de SDD, MobiAI y React Native, los agentes SDD y el comando `/mobile-init`.

Instalar el plugin **no modifica el proyecto**. Para prepararlo, abre el proyecto mobile (Android/KMP, iOS, Flutter o React Native) y ejecuta:

```text
/mobile-init
```

El comando:

- Copia los agentes necesarios para usar SDD a `.claude/agents` (o `.cursor/agents` en Cursor), sin sobrescribir los que hayas modificado a mano.
- Inicializa MobiAI, si está instalado: `mobiai brain init`, `mobiai brain scan` y `mobiai graph init` (solo los pasos que falten; nunca lo reinicializa).
- Pone las reglas de `RULES.md` al principio de `AGENTS.md` (lo crea si no existe).

Guarda la versión aplicada en `.claude/general-mobile.version` (o `.cursor/general-mobile.version`). Vuelve a ejecutar `/mobile-init` después de actualizar `general-mobile` para actualizar los agentes y las reglas de `AGENTS.md`. Si la carpeta no es un proyecto mobile, avisa y no hace nada.

Si el nombre coincide con otro comando, en Claude Code aparece como `/general-mobile:mobile-init`.

Para saltar un paso, define la variable de entorno correspondiente a `0` antes de abrir Claude Code o Cursor: `SDD_AGENTS_AUTO_COPY` (agentes), `MOBIAI_AUTO_INIT` (MobiAI) o `AGENTS_MD_AUTO_RULES` (`AGENTS.md`).

### Instalar en Claude Code

Instalar:

```text
/plugin marketplace add martajimpac/skills  #SOLO LA PRIMERA VEZ
/plugin install general-mobile@ia-skills
/plugin install android@ia-skills
```

Después, en cada proyecto mobile:

```text
/mobile-init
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

Actualiza también los plugins opcionales que tengas instalados y, si se ha actualizado `general-mobile`, ejecuta de nuevo `/mobile-init` en el proyecto.

| Comando | Descripción |
|---|---|
| `/plugin marketplace add <repositorio>` | Añade el marketplace |
| `/plugin marketplace update ia-skills` | Actualiza el catálogo |
| `/plugin install <plugin>@ia-skills` | Instala un plugin |
| `/plugin update <plugin>@ia-skills` | Actualiza un plugin |
| `/plugin` | Abre el gestor de plugins |
| `/mobile-init` | Prepara el proyecto mobile con `general-mobile` |

### Instalar en Cursor

Instala y actualiza los plugins desde **Customize → Marketplace**.
Busca `ia-skills` y selecciona los plugins necesarios para el proyecto.
Después, ejecuta `/mobile-init` en el chat del proyecto mobile (y de nuevo cada vez que actualices `general-mobile`).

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
| `general-mobile` | 19 | 5 | Base común multiplataforma, flujo SDD y agentes de desarrollo móvil.<br><sub>artifact-emulator, mobiai-analyze-crash, mobiai-brain, mobiai-crashlytics, mobiai-create-pr, mobiai-fix-issue, mobiai-graph, mobiai-mobile-debugging, mobiai-mobile-tdd, mobiai-mobile-verification, mobiai-mobile-worktrees, mobiai-react-native, mobiai-reproduce-bug, mobiai-review-code, mobiai-update, mobiai-write-tests, mobiai-writing-skills, spec-driven-development, using-mobiai</sub> |
| `android` | 23 | 5 | Desarrollo Android moderno con Kotlin, Jetpack Compose, navegación, arquitectura y testing.<br><sub>adaptive, android-cli, android-intent-security, android-jetpack-compose, android-kotlin-coroutines, android-permissions-security, android-profiler, anr-audit-and-fix, camerax, edge-to-edge, glance-canonical-layouts, jetpack-compose-performance, mobiai-android-architecture, mobiai-android-build, mobiai-android-device, mobiai-android-testing, navigation-3, navigation-event, one-shot-ui-events, restore-credentials, styles, testing-setup, verified-email</sub> |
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

