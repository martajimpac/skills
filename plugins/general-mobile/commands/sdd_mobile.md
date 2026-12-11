---
description: Prepara el proyecto mobile actual con general-mobile (agentes SDD, skills, MobiAI Brain/Graph y reglas en AGENTS.md) y comprueba que está listo para SDD
allowed-tools: Bash(bash:*)
---

Prepara el proyecto mobile actual con el plugin general-mobile ejecutando su script `scripts/project-init.sh`:

- Claude Code: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/project-init.sh" claude "<raíz del proyecto>"`
- Cursor: `bash "<carpeta del plugin general-mobile>/scripts/project-init.sh" cursor "<raíz del proyecto>"`

Usa como raíz del proyecto el directorio de trabajo actual. Usa un timeout de 5 minutos: `mobiai brain scan` puede tardar.

El script:

1. Copia los agentes SDD del plugin a `.claude/agents` (o `.cursor/agents`), sin sobrescribir los que se hayan modificado a mano.
2. Copia las skills del plugin a `.claude/skills` (o `.cursor/skills`), sin sobrescribir las que se hayan modificado a mano.
3. Inicializa MobiAI si está instalado: `mobiai brain init`, `mobiai brain scan` y `mobiai graph init` (solo los pasos que falten).
4. Pone las reglas de `RULES.md` al principio de `AGENTS.md` (lo crea si no existe).

No hagas estos pasos a mano ni modifiques el script. Cuando termine, muestra al usuario la lista de cambios que imprime el script. Si el script falla o dice que el directorio no es un proyecto mobile, muéstrale el mensaje y no hagas nada más.

## Comprobación final (lo mismo que `/sdd_init`)

Si el script ha terminado bien, comprueba a continuación que el proyecto está listo para SDD, sin que el usuario tenga que ejecutar `/sdd_init`. Usa el script de comprobación de la skill `spec-driven-development`: la copia del proyecto si existe (la acaba de copiar el paso anterior) y, si no, la del plugin:

1. `.claude/skills/spec-driven-development/scripts/sdd-check.sh` (o `.cursor/skills/...` en Cursor)
2. `${CLAUDE_PLUGIN_ROOT}/skills/spec-driven-development/scripts/sdd-check.sh`

```bash
bash "<ruta del script>" "<raíz del proyecto>"
```

Esta comprobación no modifica nada. Muestra al usuario el resultado tal como lo imprime el script: las líneas `[OK]`, `[AVISO]` y `[ERROR]`, el estado de cada funcionalidad y la línea `Resultado`. Si el resultado es `BLOQUEADO`, explica cómo corregir cada error.

$ARGUMENTS
