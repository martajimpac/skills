# Servidores MCP externos útiles

[← Volver al README](../README.md)


## Figma
```bash
claude mcp add --transport http figma -s user https://mcp.figma.com/mcp
```

## Supabase
```bash
# Todos tus proyectos
claude mcp add --transport http supabase -s user https://mcp.supabase.com/mcp

# Solo un proyecto específico (recomendado en repos)
claude mcp add --transport http supabase -s project "https://mcp.supabase.com/mcp?project_ref=<project-ref>"
```

## AWS (requiere uvx)
```bash
# Core y documentación
claude mcp add aws-core -s user -- uvx awslabs.core-mcp-server@latest
claude mcp add aws-docs -s user -- uvx awslabs.aws-documentation-mcp-server@latest

# Específicos (opcional)
claude mcp add aws-cdk -s user -- uvx awslabs.cdk-mcp-server@latest
claude mcp add aws-serverless -s user -- uvx awslabs.aws-serverless-mcp-server@latest
```

## Gestión rápida

- Autenticar (Figma/Supabase): ejecuta `/mcp` dentro de `claude`.
- Ver instalados: `claude mcp list`
- Eliminar: `claude mcp remove <nombre> -s <ámbito>`

Elige el ámbito con `-s`:

- `user`: para ti, en todos los proyectos.
- `project`: compartido con el proyecto a través de Git.
- `local`: solo para ti, en el proyecto actual.
