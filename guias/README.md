# Guías

| Guía | Para marcar |
|---|---|
| [Antes de publicar una app](antes-de-publicar-una-app.md) | [antes-de-publicar-una-app.html](antes-de-publicar-una-app.html) |

## Marcar lo hecho

Cada guía `.md` tiene un `.html` con el mismo nombre. Ábrelo con doble clic en el navegador:

- Escribe el **proyecto** y la **versión**: cada combinación guarda su propia lista (por ejemplo, `DocuMind · 1.2.0`), y en **Guardadas** vuelves a cualquiera de ellas.
- Marca las tareas: el progreso total y el de cada sección se actualizan y se guardan solos en ese navegador (`localStorage`). No se sube a ningún sitio.
- **Ocultar hechas** deja solo lo pendiente.
- **Copiar como Markdown** copia la guía con lo marcado en `[x]`, para pegarla en un PR, un issue o en `docs/` del proyecto.
- **Reiniciar** desmarca todo en ese proyecto y versión.

Las tareas se identifican por su texto: si cambias la redacción de una, pierde su marca; añadir, quitar o reordenar tareas no afecta a las demás.

## Editar una guía

Edita el `.md` (es la fuente) y regenera los `.html`:

```powershell
powershell -ExecutionPolicy Bypass -File guias\generar-html.ps1
```

`plantilla.html` es la plantilla común de todas las páginas. Para añadir una guía nueva, crea otro `.md` con tareas `- [ ]` y vuelve a generar.
