---
description: Comprueba que el proyecto está listo para el flujo SDD (MobiAI Brain, agentes, skills, reglas y estado de docs/features/*/TASKS.json)
allowed-tools: Bash(bash:*)
---

Comprueba que el proyecto actual está listo para el flujo SDD ejecutando el script de comprobación de la skill `spec-driven-development`.

Usa la copia de la skill del proyecto si existe; si no, la del plugin:

1. `.claude/skills/spec-driven-development/scripts/sdd-check.sh` (o `.cursor/skills/...` en Cursor)
2. `${CLAUDE_PLUGIN_ROOT}/skills/spec-driven-development/scripts/sdd-check.sh`

Ejecútalo así, con el directorio de trabajo actual como raíz del proyecto:

```bash
bash "<ruta del script>" "<raíz del proyecto>" $ARGUMENTS
```

`$ARGUMENTS` es opcional: el nombre de una funcionalidad para ver si ya existe en `docs/features/`.

No modifiques nada. Muestra al usuario el resultado tal como lo imprime el script:

- Las líneas `[OK]`, `[AVISO]` y `[ERROR]`.
- El estado de cada funcionalidad.
- La línea `Resultado`.

Si el resultado es `BLOQUEADO`, explica cómo corregir cada error. Normalmente se arregla ejecutando `ias sdd` en una terminal, desde la carpeta del proyecto.
