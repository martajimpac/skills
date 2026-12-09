---
description: Prepara el proyecto mobile actual con general-mobile (agentes SDD, skills, MobiAI Brain/Graph y reglas en AGENTS.md)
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

$ARGUMENTS
