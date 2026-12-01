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
│   ├── hooks/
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

# GuÃ­a de uso: IAS + Plugins IA-SKILLS

IAS mantiene actualizadas las Skills de los plugins locales. Los plugins se instalan y actualizan desde el marketplace de IA-SKILLS en Claude Code o Cursor.

## 1. CÃ³mo instalar por primera vez

1. Instala MobiAI:

```powershell
iwr -useb https://mobiai.dev/install.ps1 | iex
```

2. Clona el repositorio IA-SKILLS en `~\.ias` (el instalador busca los plugins en `~\.ias\plugins`).
3. Instala IAS ejecutando `IAS-instalador-git-staged-seguro/Install-IAS.cmd`.
4. Comprueba la instalaciÃ³n:

```powershell
ias status
ias help
```

Comprueba que:

- `ias help` muestra los comandos disponibles.
- `ias status` muestra las rutas configuradas y que son vÃ¡lidas.
- `ias update` actualiza MobiAI y sincroniza las Skills sin errores.

Si todo funciona correctamente, IAS detectarÃ¡ las Skills nuevas de MobiAI, mostrarÃ¡ su carpeta de origen y permitirÃ¡ seleccionar el plugin de destino o ignorarlas.

## 2. CÃ³mo actualizar las Skills de los plugins

Ejecuta:

```powershell
ias update
```

IAS:

- Actualiza MobiAI.
- Sincroniza las Skills existentes.
- Detecta nuevas Skills del catÃ¡logo MobiAI y muestra su carpeta de origen.
- Pregunta a quÃ© plugin aÃ±adirlas.
- Importa Skills manuales desde `~\.ias\incoming-skills\`.
- Respeta `ignoredSkills` de `config.json`.
- Detecta cambios y actualiza las versiones de los plugins modificados en los manifiestos y catÃ¡logos (`marketplace.json`) de Claude Code y Cursor.
- Hace commit y push automÃ¡ticamente, pero solo de `plugins/` y los dos catÃ¡logos. El resto de cambios (README, instalador, `bin/`â€¦) hay que publicarlos a mano.

## 3. CÃ³mo instalar y actualizar plugins en un repositorio nuevo

Si es una aplicaciÃ³n mÃ³vil, instala siempre primero `general-mobile` y despuÃ©s los plugins especÃ­ficos del proyecto:

| Proyecto | Plugins |
|---|---|
| Android | `general-mobile`, `android` |
| Android vÃ­deo | `general-mobile`, `android`, `android-video` |
| Kotlin Multiplatform | `general-mobile`, `android`, `kmp`, `ios` |
| iOS | `general-mobile`, `ios` |
| Flutter | `general-mobile`, `flutter` |
| React Native | `general-mobile` |

`android` incluye lo bÃ¡sico de Compose, seguridad, rendimiento, CameraX, widgets con Glance, credenciales y verificaciÃ³n de email. AÃ±ade solo los plugins especializados que necesites:

| Plugin | CuÃ¡ndo instalarlo |
|---|---|
| `android-play` | Engage SDK, polÃ­ticas de Google Play o Play Billing |
| `android-migration` | MigraciÃ³n a AGP 9 o de XML a Compose |
| `android-ai` | IA en el dispositivo |
| `android-wear-xr` | Relojes y gafas |

> Desde `android` 2.0.0, las skills de estos plugins ya no estÃ¡n en `android`. Si las usabas, instala el plugin correspondiente, por ejemplo: `/plugin install android-play@ia-skills`.

### QuÃ© hace `general-mobile`

AdemÃ¡s de las skills (SDD, MobiAI y React Native), la primera vez que se usa en un proyecto mobile (Android/KMP, iOS, Flutter o React Native) ejecuta un hook que prepara el proyecto automÃ¡ticamente:

- Copia los agentes necesarios para poder utilizar SDD correctamente a `.claude/agents` (o `.cursor/agents` en Cursor), sin sobrescribir los que ya existan.
- Inicializa MobiAI: `mobiai brain init`, `mobiai brain scan` y `mobiai graph init`.
- Pone las reglas de `RULES.md` al principio de `AGENTS.md` (lo crea si no existe).

Se lanza solo al instalar, actualizar o recargar el plugin (`/reload-plugins`) y al abrir la sesiÃ³n, sin tener que enviar ningÃºn mensaje. Solo actÃºa al instalar o actualizar el plugin: guarda la versiÃ³n aplicada en `.claude/general-mobile.version` (o `.cursor/â€¦`) y, mientras no cambie, no hace nada. Al actualizar, sobrescribe los agentes que no hayas modificado a mano, actualiza las reglas de `AGENTS.md` y nunca reinicializa MobiAI. Para repetirlo, borra ese fichero.

### Instalar en Claude Code

Instalar:

```text
/plugin marketplace add martajimpac/skills  #SOLO LA PRIMERA VEZ
/plugin install general-mobile@ia-skills
/plugin install android@ia-skills
```

Para aÃ±adir un plugin opcional, usa el mismo comando con su nombre:

```text
/plugin install android-play@ia-skills
```

Actualizar:

```text
/plugin marketplace update ia-skills
/plugin update general-mobile@ia-skills
/plugin update android@ia-skills
```

Actualiza tambiÃ©n los plugins opcionales que tengas instalados.

| Comando | DescripciÃ³n |
|---|---|
| `/plugin marketplace add <repositorio>` | AÃ±ade el marketplace |
| `/plugin marketplace update ia-skills` | Actualiza el catÃ¡logo |
| `/plugin install <plugin>@ia-skills` | Instala un plugin |
| `/plugin update <plugin>@ia-skills` | Actualiza un plugin |
| `/plugin` | Abre el gestor de plugins |

### Instalar en Cursor

Instala y actualiza los plugins desde **Customize â†’ Marketplace**.
Busca `ia-skills` y selecciona los plugins necesarios para el proyecto.

## 4. CÃ³mo instalar plugins externos que pueden ser Ãºtiles

### Figma
```bash
claude mcp add --transport http figma -s user https://mcp.figma.com/mcp
```

### Supabase
```bash
# Todos tus proyectos
claude mcp add --transport http supabase -s user https://mcp.supabase.com/mcp

# Solo un proyecto especÃ­fico (recomendado en repos)
claude mcp add --transport http supabase -s project "https://mcp.supabase.com/mcp?project_ref=<project-ref>"
```

### AWS (requiere uvx)
```bash
# Core y documentaciÃ³n
claude mcp add aws-core -s user -- uvx awslabs.core-mcp-server@latest
claude mcp add aws-docs -s user -- uvx awslabs.aws-documentation-mcp-server@latest

# EspecÃ­ficos (opcional)
claude mcp add aws-cdk -s user -- uvx awslabs.cdk-mcp-server@latest
claude mcp add aws-serverless -s user -- uvx awslabs.aws-serverless-mcp-server@latest
```

### GestiÃ³n rÃ¡pida

- Autenticar (Figma/Supabase): ejecuta `/mcp` dentro de `claude`.
- Ver instalados: `claude mcp list`
- Eliminar: `claude mcp remove <nombre> -s <Ã¡mbito>`

Elige el Ã¡mbito con `-s`:

- `user`: para ti, en todos los proyectos.
- `project`: compartido con el proyecto a travÃ©s de Git.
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

Ejecuta `ias update` para actualizar MobiAI, sincronizar las Skills existentes, importar Skills nuevas, sincronizar la estructura completa de los plugins locales (incluidos agentes, hooks, scripts y recursos), crear los manifiestos `plugin.json` que falten, registrar los plugins en `marketplace.json`, actualizar esta sección del README, incrementar las versiones PATCH modificadas y publicar los cambios mediante Git.

`config.json` es configuración local y no se publica. IAS limita el commit a los plugins, el marketplace, este README y los archivos de código IAS gestionados; no incluye configuraciones personales.

