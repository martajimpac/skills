# Plugins: cuáles instalar y cómo

[← Volver al README](../README.md)

## Qué plugins instalar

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

## Para qué sirve cada plugin

### `general-mobile` — base para cualquier proyecto mobile

Define **cómo se trabaja**, sea cual sea la plataforma. Instálalo siempre.

- **Flujo SDD** (`spec-driven-development`): guía cada funcionalidad nueva por especificación, plan técnico, aprobación, implementación y validación. Usa los agentes `requirements-analyst`, `android-architect`, `android-developer` y `code-reviewer`. Antes de empezar comprueba que el proyecto está listo (lo mismo que `/sdd_init`). Guarda los documentos de cada funcionalidad (`SPEC.md`, `PLAN.md` y el estado de las tareas en `TASKS.json`) en `docs/features/<nombre-de-la-funcionalidad>/` (antes en `ai-docs/`). Ver [sdd.md](sdd.md).
- **Disciplina de desarrollo**: TDD antes de implementar (`mobiai-mobile-tdd`), depuración sistemática antes de proponer un arreglo (`mobiai-mobile-debugging`), verificación con evidencias antes de dar algo por terminado (`mobiai-mobile-verification`) y worktrees para trabajar aislado (`mobiai-mobile-worktrees`).
- **Bugs y crashes**: analizar un crash a partir de un stack trace, log o captura (`mobiai-analyze-crash`), investigar incidencias de Firebase Crashlytics (`mobiai-crashlytics`), reproducir un bug en un dispositivo o emulador (`mobiai-reproduce-bug`) y resolver tickets (`mobiai-fix-issue`).
- **Calidad y entrega**: revisión de código mobile: ciclo de vida, fugas de memoria e hilos (`mobiai-review-code`), escribir tests (`mobiai-write-tests`) y comprobaciones antes de hacer push o abrir un PR (`mobiai-create-pr`).
- **Conocimiento del proyecto**: MobiAI Brain guarda y consulta decisiones, workarounds y bugs resueltos del proyecto (`mobiai-brain`). MobiAI Graph responde preguntas de impacto: quién llama a qué y dónde se usa algo (`mobiai-graph`).
- **React Native** (`mobiai-react-native`): compilar, probar y depurar, además de navegación y gestión de estado.
- **Utilidades**: cómo usar las skills MobiAI (`using-mobiai`), actualizar el CLI `mobiai` (`mobiai-update`), crear skills nuevas (`mobiai-writing-skills`) y previsualizar artifacts (`artifact-emulator`).
- **`ias sdd`** (o el comando `/sdd_mobile`): prepara el proyecto copiando en él los agentes SDD y **todas las skills de `general-mobile`** (ver [sdd.md](sdd.md)).
- **Comando `/sdd_init`**: comprueba que el proyecto está listo para SDD y muestra el estado de cada funcionalidad (ver [sdd.md](sdd.md)).

### `android` — desarrollo Android moderno

Lo necesario en cualquier app Android con Kotlin y Jetpack Compose. También incluye los agentes SDD.

- **Proyecto y herramientas**: entender la arquitectura y dónde hacer cambios (`mobiai-android-architecture`), Gradle, flavors y errores de build (`mobiai-android-build`), adb, logcat, capturas y emuladores (`mobiai-android-device`) y el CLI `android` (`android-cli`).
- **UI con Compose**: estado y patrones declarativos (`android-jetpack-compose`), rendimiento y recomposiciones (`jetpack-compose-performance`), eventos puntuales como navegación o Snackbars (`one-shot-ui-events`), Styles API (`styles`), pantallas adaptables a tablets y plegables (`adaptive`) y edge-to-edge (`edge-to-edge`).
- **Navegación**: Navigation 3 (`navigation-3`) y gesto atrás predictivo (`navigation-event`).
- **Asincronía**: corrutinas, Flow y StateFlow (`android-kotlin-coroutines`).
- **Testing**: estrategia y configuración de tests (`testing-setup`) y tests unitarios y de UI (`mobiai-android-testing`).
- **Rendimiento**: perfilado y diagnóstico (`android-profiler`) y detección y corrección de ANRs (`anr-audit-and-fix`).
- **Seguridad**: Intents (`android-intent-security`) y permisos y componentes IPC (`android-permissions-security`).
- **Funcionalidades**: cámara con CameraX (`camerax`), widgets con Glance (`glance-canonical-layouts`), restaurar credenciales al cambiar de dispositivo (`restore-credentials`) y obtener un email verificado (`verified-email`).

### `android-play` — Google Play

- Integrar y depurar Engage SDK (`engage-sdk-integration`).
- Actualizar o migrar Play Billing Library (`play-billing-library-version-upgrade`).
- Auditar el cumplimiento de las políticas de Google Play (`play-policy-insights`).

### `android-migration` — modernizar proyectos existentes

- Actualizar a Android Gradle Plugin 9 (`agp-9-upgrade`).
- Migrar pantallas de XML/Views a Jetpack Compose (`migrate-xml-views-to-jetpack-compose`).

### `android-ai` — IA en el dispositivo

- Ejecutar un LLM de texto en el dispositivo con LiteRT-LM (`litert-lm`).
- Inferencia con modelos LiteRT `.tflite` (`litert-runtime`).
- IA generativa con ML Kit GenAI Prompt API (`ml-kit-genai-prompt-api`).

### `android-video` — vídeo, TV y coche

- Enviar contenido a Google Cast con Media3 (`media3-cast-integration`).
- Migrar apps de Android TV de Leanback a Compose for TV (`leanback-to-compose-tv-migration`).
- Adaptar apps de vídeo, juegos y navegadores a Android Automotive con el coche aparcado (`android-for-cars-parked-apps`).

### `android-wear-xr` — relojes y gafas

- UI de Wear OS con Compose Material 3 (`wear-compose-m3`).
- Widgets de Wear OS con Glance Wear (`wear-widgets`).
- Apps Android XR proyectadas para gafas con pantalla, con Jetpack Compose Glimmer (`display-glasses-with-jetpack-compose-glimmer`).
- Acceso al hardware de los dispositivos proyectados (`projected-hardware`).

### `ios` — desarrollo iOS

- Entender la arquitectura del proyecto y dónde hacer cambios (`mobiai-ios-architecture`).
- Schemes, errores de build, CocoaPods y SPM (`mobiai-ios-build`).
- Simulador: simctl, capturas y logs (`mobiai-ios-device`).
- Tests unitarios, de UI y de snapshot (`mobiai-ios-testing`).

### `kmp` — Kotlin Multiplatform

- Código compartido, `expect`/`actual`, implementaciones por plataforma, compilación y tests (`mobiai-kmp`). Úsalo junto con `android` e `ios`.

### `flutter` — Flutter

- Compilar, probar y depurar proyectos Flutter/Dart, gestión de estado y estructura del proyecto (`mobiai-flutter`).

## Elegir los plugins con `ias plugins` (recomendado)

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

## Instalar los plugins a mano

Lo normal es usar `ias plugins` (ver arriba). Si prefieres hacerlo a mano en Claude Code, dentro de `claude` en la carpeta del proyecto:

1. Añade el marketplace, solo la primera vez en cada equipo (si seguiste la [instalación del harness](../README.md#instalar-el-harness-una-vez-por-equipo), ya está):

   ```text
   /plugin marketplace add martajimpac/skills
   ```

2. Instala `general-mobile` y los plugins de tu tipo de proyecto (ver [Qué plugins instalar](#qué-plugins-instalar)):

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

   Ejecuta solo las líneas de los plugins que necesites.

3. Prepara el proyecto desde una terminal en su carpeta, si aún no lo has hecho:

   ```powershell
   ias sdd
   ```

Para actualizar los plugins:

```text
/plugin marketplace update ia-skills
/plugin update <plugin>@ia-skills
```

Hazlo con cada plugin que tengas instalado y, si se ha actualizado `general-mobile`, ejecuta de nuevo `ias sdd` en el proyecto.

| Comando | Descripción |
|---|---|
| `/plugin marketplace add martajimpac/skills` | Añade el marketplace (una vez por equipo) |
| `/plugin marketplace update ia-skills` | Actualiza el catálogo |
| `/plugin install <plugin>@ia-skills` | Instala un plugin |
| `/plugin update <plugin>@ia-skills` | Actualiza un plugin |
| `/plugin uninstall <plugin>@ia-skills` | Desinstala un plugin |
| `/plugin` | Abre el gestor de plugins |
| `ias sdd` (terminal) | Prepara el proyecto mobile con `general-mobile` y comprueba que está listo para SDD |
| `/sdd_mobile` | Lo mismo que `ias sdd`, desde el chat (sin IAS) |
| `/sdd_init` | Comprueba que el proyecto está listo para SDD y muestra el estado de las funcionalidades |

## Instalar en Cursor

Instala y actualiza los plugins desde **Customize → Marketplace**.
Busca `ia-skills` y selecciona los plugins necesarios para el proyecto.
Prepara el proyecto con `ias sdd --cursor` en una terminal (o `/sdd_mobile` en el chat), y de nuevo cada vez que actualices `general-mobile`.
