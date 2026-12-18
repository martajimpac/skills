# Antes de publicar una app

Lista de cosas que repasar antes de subir una versión a Google Play o al App Store. Sirve para la primera publicación y para cada actualización: marca lo que aplique y salta lo que no.

> Los requisitos de las tiendas cambian cada año (nivel de API, privacidad, políticas). Antes de una publicación importante, confirma los vigentes en la documentación oficial de [Google Play](https://support.google.com/googleplay/android-developer/answer/11926878) y de [App Store Review](https://developer.apple.com/app-store/review/guidelines/). Para revisar las políticas de Play sobre el código, el plugin `android-play` tiene la skill `play-policy-insights`.

## 1. Código y calidad

- [ ] Todos los tests pasan: `ias test --all` (unitarios e instrumentados).
- [ ] `gradlew lintRelease` sin errores; revisa los avisos de seguridad y de rendimiento.
- [ ] No queda código de depuración: logs con datos personales, `TODO` críticos, pantallas o menús de debug, URLs de entornos de prueba, datos de login precargados (solo en el source set `debug`).
- [ ] `BuildConfig.DEBUG` y los flags de funcionalidades tienen el valor de producción.
- [ ] Las claves y secretos no están en el código ni en el repositorio (`local.properties`, `google-services.json` según el caso, keystores).
- [ ] La app apunta al backend de producción y este está desplegado y migrado antes que la app.
- [ ] Si hay cambios de base de datos (Room, Core Data), hay migración y está probada desde la versión publicada anterior, no solo en instalación limpia.
- [ ] Se ha probado la actualización sobre la versión anterior instalada (datos, sesión y preferencias se conservan).

## 2. Build de release (Android)

- [ ] `versionCode` incrementado y `versionName` actualizado.
- [ ] `targetSdk` al nivel que exige Google Play este año y `compileSdk` al día.
- [ ] R8 activado (`isMinifyEnabled = true`, `isShrinkResources = true`) y la app probada **en release**: las reglas de ProGuard que faltan solo fallan ahí (serialización, Retrofit, reflexión).
- [ ] El archivo `mapping.txt` se sube a Play Console (y a Crashlytics) para desofuscar los crashes.
- [ ] Bibliotecas nativas compatibles con páginas de memoria de 16 KB (obligatorio en Play para apps que apuntan a Android 15 o superior).
- [ ] Se genera un **AAB** (`gradlew bundleRelease`), no un APK.
- [ ] Firma: Play App Signing activado; la clave de subida (upload key) y sus contraseñas guardadas en un sitio seguro fuera del repositorio, con copia de seguridad.
- [ ] Baseline Profile generado si el arranque o el scroll importan.
- [ ] Tamaño de la descarga revisado en Play Console (App bundle explorer); sin recursos ni dependencias que no se usan.

## 3. Comportamiento en dispositivos reales

- [ ] Probada en release en al menos un móvil de gama baja, uno actual y una tablet o plegable si la app los soporta.
- [ ] Versión mínima de Android (`minSdk`) y la última versión probadas.
- [ ] Sin conexión, con conexión lenta y al recuperar la conexión: mensajes claros, sin bloqueos ni pérdida de datos.
- [ ] Rotación, modo multiventana, tema oscuro, tamaño de fuente grande e idioma de derecha a izquierda si aplica.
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
