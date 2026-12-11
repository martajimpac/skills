# IAS: instalar y mantener las Skills

[← Volver al README](../README.md)

IAS es el CLI (`ias`) que mantiene al día las Skills de los plugins de este repositorio y prepara los proyectos. Comandos: `ias help`.

| Comando | Qué hace |
|---|---|
| `ias sdd [ruta] [--cursor]` | Prepara el proyecto para SDD y lo comprueba (ver [sdd.md](sdd.md)). |
| `ias plugins [ruta]` | Elige los plugins del proyecto (ver [plugins.md](plugins.md)). |
| `ias update` | Actualiza MobiAI, sincroniza las Skills de los plugins y publica los cambios. |
| `ias status` | Comprueba las rutas configuradas. |
| `ias help` | Muestra la ayuda. |

## Instalar IAS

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

## Actualizar las Skills: `ias update`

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
- Hace commit y push automáticamente de `plugins/`, los dos catálogos, `README.md`, `docs/` y el código de IAS (`bin/`). Nunca incluye `config.json`, que es tu configuración local.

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

## Publicar cambios hechos a mano en un plugin

Claude Code y Cursor solo actualizan un plugin si cambia su versión. Después de modificar algo en `plugins/general-mobile/` (por ejemplo, el comando), ejecuta `ias update`: detecta el cambio, sube la versión PATCH en los manifiestos y en los dos `marketplace.json` y lo publica. Después, en cada equipo: `/plugin marketplace update ia-skills`, `/plugin update general-mobile@ia-skills` y `ias sdd` en el proyecto.
