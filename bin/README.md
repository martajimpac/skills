# bin: CLI `ias`

Esta carpeta contiene el CLI `ias` y su instalador. Todo se ejecuta en Windows (PowerShell 5.1 o posterior).

| Archivo | Qué es |
|---|---|
| `Install-IAS.cmd` | Instalador. Lanza `install-ias.ps1`. |
| `install-ias.ps1` | Lógica del instalador. |
| `ias.cmd` | Punto de entrada de `ias`. Lanza `ias-core.ps1` con los argumentos. |
| `ias-core.ps1` | Comandos `sdd`, `plugins`, `update`, `status`, `test` y `help`. |
| `ias-test.ps1` | Comando `ias test`. |
| `ias-test-init.gradle` | Init script de Gradle que usa `ias test` para encontrar los tests de todos los módulos. |

## Instalar: `Install-IAS.cmd`

Desde el clon de IA-SKILLS (normalmente `~\.ias`):

```powershell
~\.ias\bin\Install-IAS.cmd
```

1. Comprueba que la carpeta es el repositorio IA-SKILLS (`plugins\` y `.claude-plugin\marketplace.json`).
2. Añade `bin` al PATH del usuario y quita del PATH otras instalaciones de `ias`. Abre una terminal nueva después.
3. Crea `config.json` con las rutas de este equipo si falta. Si existe, corrige las rutas que apunten a otro usuario o equipo.
4. Comprueba los requisitos: Git, bash de Git for Windows, Python o Node, Claude Code y, como aviso, MobiAI.
5. Muestra `ias help`.

Se puede ejecutar varias veces: solo cambia lo que falta. Con `-NoPath` no toca el PATH.

## Ejecutar los tests: `ias test`

Ejecuta todos los tests de un proyecto mobile con una sola orden, lo más rápido posible, y resume el resultado.

```powershell
ias test                      # proyecto de la carpeta actual
ias test C:\ruta\al\proyecto
```

### Qué hace

- **Gradle (Android, KMP, JVM):** busca `gradlew.bat` subiendo desde la carpeta indicada y ejecuta una sola vez:

  ```text
  gradlew -I bin\ias-test-init.gradle iasTests --parallel --build-cache --continue
  ```

  El init script registra la tarea `iasTests`, que depende de las tareas de test de todos los módulos:
  - Android: `test<Flavor>DebugUnitTest` (solo el build type debug, nunca release).
  - JVM y KMP: `test`, `jvmTest`, `desktopTest`, `testAndroidHostTest`…
  - Con `--android`: `connected<Flavor>DebugAndroidTest`.

  No modifica el proyecto: el init script solo se carga durante esa ejecución. Es compatible con el configuration cache.
- **Flutter:** si encuentra `pubspec.yaml`, ejecuta `flutter test`.
- Al terminar lee los informes `build/**/TEST-*.xml` de esa ejecución y muestra el resumen:

  ```text
  [IAS] Tests: 112 ejecutados, 111 correctos, 1 fallidos, 0 ignorados (3,9 s de test).
    [FALLO] app > com.ejemplo.CartTest.given expired promotion when invoke then discount is zero
            expected:<0.0> but was:<10.0>
    Informes HTML: C:\...\app\build\reports
  [IAS] Tests unitarios: FALLO (gradlew salió con 1) en 00:27.
  ```

- Sale con código distinto de 0 si algún test falla, así que sirve en scripts y hooks.

### Por qué es rápido

- Una sola invocación de Gradle para todos los módulos, con el daemon activo.
- `--parallel` (módulos en paralelo) y `--build-cache`.
- Varias JVM de test por módulo (`maxParallelForks`: la mitad de los núcleos, máximo 4) si el proyecto no lo ha configurado.
- Solo debug: no compila ni prueba release.
- Si nada ha cambiado, Gradle salta los tests (`UP-TO-DATE`) y termina en segundos. Usa `--rerun` para forzarlos.
- `--continue`: un módulo que falla no detiene el resto, y ves todos los fallos de una vez.

### Opciones

| Opción | Qué hace |
|---|---|
| `--all` | Unitarios y, si pasan, instrumentados. Necesita un dispositivo o emulador (`adb devices`). |
| `--android` | Solo instrumentados. |
| `--module <m>` | Solo ese módulo. Repetible o separado por comas: `--module app,shared`. |
| `--tests <patrón>` | Filtra clases o métodos: `"*ViewModelTest"`, `"*.CartTest.given*"`. En instrumentados, filtra por clase. |
| `--variant <v>` | Build type de Android (por defecto `debug`). |
| `--flavor <f>` | Solo los variants de ese flavor. |
| `--rerun` | Ejecuta los tests aunque estén al día o en la caché de build. |
| `--forks <n>` | JVM de test en paralelo por módulo. |
| `--offline` | Gradle sin red. |
| `--no-summary` | No lee los informes XML al terminar. |
| `--help` | Muestra la ayuda. |

Ejemplos:

```powershell
ias test --rerun                              # todos los unitarios, aunque no haya cambios
ias test --module app --tests "*CartViewModelTest"
ias test --all                                # unitarios + instrumentados
ias test --flavor prod
```

## Comandos útiles de Gradle

Para ejecutar desde la raíz del proyecto (`.\gradlew` en PowerShell, `./gradlew` en bash). Sustituye `app` por el módulo y `Debug` por tu variant (`ProdDebug` si hay flavors).

### Tests

| Comando | Qué hace |
|---|---|
| `gradlew :app:testDebugUnitTest` | Unitarios de un módulo. |
| `gradlew :app:testDebugUnitTest --tests "*.CartViewModelTest"` | Una clase de test. |
| `gradlew :app:testDebugUnitTest --tests "*.CartViewModelTest.given*"` | Los métodos que coinciden. |
| `gradlew :app:testDebugUnitTest --rerun` | Fuerza la ejecución aunque esté al día. |
| `gradlew :app:connectedDebugAndroidTest` | Instrumentados en el dispositivo conectado. |
| `gradlew :app:connectedDebugAndroidTest "-Pandroid.testInstrumentationRunnerArguments.class=com.ejemplo.LoginTest"` | Una clase instrumentada. |
| `gradlew :app:testDebugUnitTest --tests "*.MiTest" -i` | Con log detallado (salida de los tests incluida). |

Informes: `app/build/reports/tests/testDebugUnitTest/index.html` (unitarios) y `app/build/reports/androidTests/connected/` (instrumentados).

### Compilar e instalar

| Comando | Qué hace |
|---|---|
| `gradlew assembleDebug` | Genera el APK de debug (`app/build/outputs/apk/debug/`). |
| `gradlew installDebug` | Compila e instala en el dispositivo conectado. |
| `gradlew :app:compileDebugKotlin` | Solo compila Kotlin: lo más rápido para ver errores de compilación. |
| `gradlew bundleRelease` | Genera el AAB para Google Play (`app/build/outputs/bundle/release/`). |
| `gradlew assembleRelease` | APK de release (firmado si hay `signingConfig`). |
| `gradlew clean` | Borra `build/` de todos los módulos. Úsalo solo si sospechas de la caché. |

### Calidad

| Comando | Qué hace |
|---|---|
| `gradlew lintDebug` | Android Lint (`app/build/reports/lint-results-debug.html`). |
| `gradlew lintRelease` | Lint de release: el que importa antes de publicar. |
| `gradlew detekt` / `gradlew ktlintCheck` | Análisis estático, si el proyecto tiene el plugin. |
| `gradlew check` | Todas las verificaciones (tests, lint…). Lento: incluye release. |

### Dependencias y diagnóstico

| Comando | Qué hace |
|---|---|
| `gradlew :app:dependencies --configuration debugRuntimeClasspath` | Árbol de dependencias de un variant. |
| `gradlew :app:dependencyInsight --dependency okhttp --configuration debugRuntimeClasspath` | Por qué está una dependencia y qué versión gana. |
| `gradlew tasks` / `gradlew :app:tasks --all` | Tareas disponibles. |
| `gradlew projects` | Módulos del proyecto. |
| `gradlew build --scan` | Build scan con tiempos y problemas (lo publica en scans.gradle.com). |
| `gradlew assembleDebug --profile` | Informe local de tiempos (`build/reports/profile/`). |
| `gradlew --status` / `gradlew --stop` | Ver o parar los daemons de Gradle (cuando algo se queda colgado). |
| `gradlew wrapper --gradle-version <x.y>` | Actualiza la versión del wrapper. |

### Opciones que combinan con cualquier tarea

| Opción | Qué hace |
|---|---|
| `--offline` | Sin red; usa la caché de dependencias. |
| `--continue` | No para en el primer módulo que falla. |
| `--dry-run` (`-m`) | Muestra las tareas que se ejecutarían, sin ejecutarlas. |
| `-x <tarea>` | Excluye una tarea (`-x lint`). |
| `--info` / `--stacktrace` | Más log / traza completa del error. |
| `--warning-mode all` | Muestra todas las deprecaciones y de dónde vienen. |
| `--refresh-dependencies` | Vuelve a descargar las dependencias. |

### adb

| Comando | Qué hace |
|---|---|
| `adb devices` | Dispositivos y emuladores conectados. |
| `adb logcat --pid=$(adb shell pidof -s <paquete>)` | Logcat solo de tu app (bash). |
| `adb shell pm clear <paquete>` | Borra los datos de la app. |
| `adb uninstall <paquete>` | Desinstala la app. |
| `adb install -r app-debug.apk` | Instala o reinstala un APK. |
| `adb shell am start -W -a android.intent.action.VIEW -d "<url>" <paquete>` | Prueba un deep link. |
| `adb exec-out screencap -p > captura.png` | Captura de pantalla (bash). |
| `adb shell settings put global animator_duration_scale 0` | Desactiva animaciones (también `window_` y `transition_animation_scale`) para tests de UI. |
