# Antes de publicar una app

Lista de cosas que repasar antes de subir una versión a Google Play o al App Store. Sirve para la primera publicación y para cada actualización: marca lo que aplique y salta lo que no.

**Para ir marcando lo hecho**, abre [antes-de-publicar-una-app.html](antes-de-publicar-una-app.html) en el navegador: guarda el progreso por proyecto y versión.

> Los requisitos de las tiendas cambian cada año (nivel de API, privacidad, políticas). Antes de una publicación importante, confirma los vigentes en la documentación oficial de [Google Play](https://support.google.com/googleplay/android-developer/answer/11926878) y de [App Store Review](https://developer.apple.com/app-store/review/guidelines/). Para revisar las políticas de Play sobre el código, el plugin `android-play` tiene la skill `play-policy-insights`.

## 1. Código y calidad

- [ ] **Lanza todos los tests** y que pasen: `ias test --all --rerun` (unitarios e instrumentados, sin aprovechar resultados anteriores).
- [ ] Existen tests de los flujos críticos de sesión, y pasan:
  - **Login**: credenciales correctas, incorrectas, error de red y estado de carga.
  - **Registro**: datos válidos, validaciones (email, contraseña), usuario ya existente y error de red.
  - **Sesión guardada**: tras el login la sesión se persiste, la app arranca ya autenticada después de cerrarla (y tras la muerte del proceso), el token se renueva o caduca bien y el logout la borra.
- [ ] `gradlew lintRelease` sin errores; revisa los avisos de seguridad y de rendimiento.
- [ ] No queda código de depuración: logs con datos personales, `TODO` críticos, pantallas o menús de debug, URLs de entornos de prueba, datos de login precargados (solo en el source set `debug`).
- [ ] `BuildConfig.DEBUG` y los flags de funcionalidades tienen el valor de producción.
- [ ] **No se traga ninguna `CancellationException`**: en las corrutinas, los `catch (e: Exception)`, `catch (e: Throwable)` y `runCatching { }` también capturan la cancelación; si no se relanza, la corrutina sigue viva al salir de la pantalla o al cancelar una búsqueda (trabajo y llamadas de más, estados que llegan tarde, fugas). Búscalos y relánzala:

  ```kotlin
  try { repository.load() }
  catch (e: CancellationException) { throw e }
  catch (e: Exception) { _state.value = UiState.Error(e) }
  ```

  Con `runCatching`, usa un helper que relance la cancelación (o `ensureActive()` en el `onFailure`). Búsqueda rápida: `git grep -n -E "catch \(e: (Exception|Throwable)\)|runCatching"`.
- [ ] **No hay contraseñas ni secretos hardcodeados**: ni contraseñas de prueba, ni claves de API, ni tokens, ni la contraseña del keystore en `build.gradle(.kts)`. Búscalos antes de publicar:

  ```bash
  git grep -n -i -E "password|passwd|contraseña|secret|api[_-]?key|token|Bearer " -- ':!*.md'
  ```

  Los secretos van en `local.properties`, variables de entorno o el gestor de secretos del CI, nunca en el repositorio (tampoco keystores ni `google-services.json` cuando no deba ser público).
- [ ] **La URL del backend es la de release**: comprueba la `BASE_URL` del build type `release` (`buildConfigField`, flavors o `gradle.properties`) y míralo en el APK/AAB de release, no en el de debug. Ningún `localhost`, `10.0.2.2`, IP local, `staging` ni `dev`.
- [ ] El backend de producción está desplegado y migrado antes que la app.
- [ ] **Migraciones revisadas**: si cambió el esquema de la base de datos (Room, Core Data) hay migración para cada salto de versión, `exportSchema = true` con los esquemas versionados en Git, y un test de migración (`MigrationTestHelper`) desde la versión publicada anterior, no solo instalación limpia.
- [ ] **Room en release sin `fallbackToDestructiveMigration`**: en release debe estar desactivado (no llamar a `fallbackToDestructiveMigration()`, o pasarle `false` / limitarlo a debug con `if (BuildConfig.DEBUG)`). Si está activo, una migración que falta borra en silencio los datos de los usuarios.
- [ ] Migraciones del lado del servidor y de preferencias (DataStore, SharedPreferences) también revisadas.
- [ ] Se ha probado la actualización sobre la versión anterior instalada (datos, sesión y preferencias se conservan).

## 2. Build de release (Android)

- [ ] `versionCode` incrementado y `versionName` actualizado.
- [ ] `targetSdk` al nivel que exige Google Play este año y `compileSdk` al día.
- [ ] R8 activado (`isMinifyEnabled = true`, `isShrinkResources = true`) y la app probada **en release**: las reglas de ProGuard que faltan solo fallan ahí (serialización, Retrofit, reflexión).
- [ ] **R8 activado y la carpeta de los DTO excluida**: con `isMinifyEnabled = true`, `proguard-rules.pro` tiene una regla `-keep` para el paquete de los DTO (las clases que se convierten a JSON y desde JSON) y de las entidades que se serializan, para que R8 no les cambie el nombre ni les quite campos. Si falta, la app de release recibe objetos vacíos o falla al leer la API aunque en debug funcione. Por ejemplo:

  ```
  -keep class com.ejemplo.app.data.remote.dto.** { *; }
  ```

  Con Gson o Moshi por reflexión es imprescindible; con kotlinx.serialization o Moshi con codegen, revisa también las reglas que piden. Compruébalo con una llamada real a la API en el build de release.
- [ ] El archivo `mapping.txt` se sube a Play Console (y a Crashlytics) para desofuscar los crashes.
- [ ] Bibliotecas nativas compatibles con páginas de memoria de 16 KB (obligatorio en Play para apps que apuntan a Android 15 o superior).
- [ ] Se genera un **AAB** (`gradlew bundleRelease`), no un APK.
- [ ] Firma: Play App Signing activado; la clave de subida (upload key) y sus contraseñas guardadas en un sitio seguro fuera del repositorio, con copia de seguridad.
- [ ] Baseline Profile generado si el arranque o el scroll importan.
- [ ] Tamaño de la descarga revisado en Play Console (App bundle explorer); sin recursos ni dependencias que no se usan.

## 3. Comportamiento en dispositivos reales

- [ ] Probada en release en al menos un móvil de gama baja, uno actual y una tablet o plegable si la app los soporta.
- [ ] **Distintos niveles de API**: probada al menos en el `minSdk`, en una versión intermedia y en la última (por ejemplo, con emuladores de cada una). Atención a los cambios de comportamiento por versión: permisos de notificaciones (13+), fotos y vídeos (13+/14+), servicios en primer plano (14+), edge-to-edge obligatorio (15+), alarmas exactas (12+/14+).
- [ ] Sin conexión, con conexión lenta y al recuperar la conexión: mensajes claros, sin bloqueos ni pérdida de datos.
- [ ] **Cachés para no llamar a la API sin necesidad**: los datos que cambian poco (catálogos, configuración, perfil) se guardan en local (Room, DataStore o caché HTTP de OkHttp) y se muestran desde ahí; solo se vuelve a pedir a la API al caducar, al refrescar o cuando hay cambios. Comprueba en el log de red (o en el Network Inspector) que abrir y volver a una pantalla, rotar o volver de segundo plano no repite las mismas peticiones, y que el `ViewModel` no las relanza en cada recomposición.
- [ ] **Texto en tamaño grande**: con el tamaño de fuente y de pantalla al máximo (Ajustes → Pantalla; Android 14+ llega al 200 %) ningún texto se corta, se solapa ni queda fuera de un botón; las pantallas hacen scroll y los diálogos caben. Usa `sp` para el texto y evita alturas fijas.
- [ ] Rotación, modo multiventana, tema oscuro e idioma de derecha a izquierda si aplica.
- [ ] **Segundo plano**: al mandar la app a segundo plano y volver (también después de horas) mantiene el estado y la sesión; las tareas en segundo plano (WorkManager, sincronización, subidas, descargas) terminan o se reanudan con la app cerrada, con el modo Doze y el ahorro de batería activos; los servicios en primer plano muestran su notificación y declaran su tipo; no hay trabajo innecesario que gaste batería.
- [ ] Muerte del proceso: la app restaura el estado (opciones de desarrollador → "No mantener actividades").
- [ ] Permisos: se piden en contexto, la app funciona si se deniegan y se explica cómo activarlos.
- [ ] Notificaciones: permiso `POST_NOTIFICATIONS` (Android 13+), canales creados, el toque abre la pantalla correcta.
- [ ] Deep links y App Links verificados (`adb shell am start -W -a android.intent.action.VIEW -d "<url>" <paquete>`).
- [ ] Edge-to-edge: nada queda bajo la barra de estado, la de navegación o el teclado.
- [ ] Accesibilidad: TalkBack recorre las pantallas principales, los botones tienen descripción, contraste suficiente y áreas táctiles de 48 dp.
- [ ] Rendimiento: arranque en frío razonable, sin ANR ni tirones en listas (revisa Android Vitals de la versión anterior).

## 4. Seguridad y privacidad

- [ ] Todo el tráfico va por HTTPS; `network_security_config` sin excepciones de depuración en release.
- [ ] Tokens y datos sensibles cifrados (Keystore, DataStore cifrado); nada sensible en logs ni en copias de seguridad (`allowBackup` / `dataExtractionRules`).
- [ ] Componentes exportados (`exported="true"`) revisados: solo los necesarios, con permisos o validación de los intents.
- [ ] WebViews: sin JavaScript ni acceso a archivos si no hacen falta.
- [ ] Política de privacidad publicada en una URL pública y enlazada en la app y en la ficha.
- [ ] Si la app permite crear cuenta, también permite **eliminarla** desde la app y desde una web (lo exigen Google Play y Apple).
- [ ] Analítica y publicidad: consentimiento (RGPD/CMP) antes de recoger datos cuando aplique.

## 5. Monitorización

- [ ] Crashlytics (u otra herramienta) activado en release y probado con un crash de prueba.
- [ ] Analítica de los eventos clave de la versión comprobada.
- [ ] Se sabe dónde mirar después de publicar: Android Vitals, Crashlytics, reseñas.
- [ ] Si hay forzado de actualización o configuración remota (Remote Config, In-App Updates), está probado.

## 6. Google Play Console

- [ ] **Data safety** (Seguridad de los datos) actualizado con lo que recogen la app **y sus SDK**.
- [ ] Declaraciones al día: ID de publicidad, permisos sensibles (ubicación en segundo plano, fotos y vídeos, SMS, accesibilidad, alarmas exactas, tipos de servicio en primer plano), acceso a todos los archivos.
- [ ] Clasificación de contenido, público objetivo (y política de familias si hay menores), app de noticias, app gubernamental o sanitaria si aplica.
- [ ] Acceso para la revisión: usuario y contraseña de prueba si hay login, y que sigan funcionando.
- [ ] Ficha de la tienda: título, descripción corta y larga, icono 512×512, gráfico destacado 1024×500, capturas de móvil (y de tablet si la soporta), en cada idioma.
- [ ] Notas de la versión escritas en cada idioma.
- [ ] Cuentas personales nuevas: la prueba cerrada previa con el mínimo de testers y días que exige Play antes de pasar a producción.
- [ ] Publicación por fases: pista interna → cerrada → producción con **lanzamiento progresivo** (por ejemplo, 10 % → 50 % → 100 %) vigilando crashes.
- [ ] Países, precio y compras dentro de la app (productos y suscripciones activos, probados con cuentas de prueba de licencia).

## 7. App Store (iOS), si también se publica

- [ ] Número de build incrementado y versión (`CFBundleShortVersionString`) actualizada.
- [ ] Probada en TestFlight con el build de release, en el iOS mínimo y en el último.
- [ ] Manifiesto de privacidad (`PrivacyInfo.xcprivacy`) de la app y de los SDK, con las APIs de motivo obligatorio declaradas.
- [ ] Etiquetas de privacidad (App Privacy) en App Store Connect coherentes con lo que hace la app.
- [ ] App Tracking Transparency si se rastrea entre apps.
- [ ] Si hay login con Google, Facebook u otros, también "Iniciar sesión con Apple" (salvo las excepciones de la guía 4.8).
- [ ] Cumplimiento de exportación: `ITSAppUsesNonExemptEncryption` en `Info.plist`.
- [ ] Textos de los permisos (`NS...UsageDescription`) claros y en cada idioma.
- [ ] Capturas en los tamaños obligatorios, notas para el revisor con cuenta de prueba e instrucciones.
- [ ] Compras dentro de la app con StoreKit y botón "Restaurar compras" si hay contenido no consumible o suscripciones.

## 8. Después de publicar

- [ ] Etiqueta de la versión en Git (`git tag v1.2.3`) y la rama de release integrada.
- [ ] Crashes y ANR vigilados las primeras 24-48 h antes de ampliar el lanzamiento progresivo.
- [ ] Reseñas nuevas leídas y respondidas.
- [ ] Problemas encontrados apuntados para la siguiente versión (y en MobiAI Brain si son lecciones que reutilizar).
