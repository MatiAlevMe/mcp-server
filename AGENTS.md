# AGENTS.md — mcp-server

Reglas para agentes que trabajan en este repositorio. Complementa las instrucciones globales.

## Alcance

Servidor MCP Ruby de solo lectura: raíces de archivos, Git y SQL opcional de MySQL. Es una referencia
independiente; no se integra en otros repositorios ni en la plantilla de proyectos.

## Ramas e integración

- `main` es la única rama permanente y la única que se publica.
- Ramas cortas: `feat/<slug>`, `fix/<slug>`, `docs/<slug>` o `chore/<slug>`, en ASCII.
- Cada unidad de trabajo vive en su worktree; el árbol principal solo integra y verifica.
- Una rama por worktree, con la sesión movida dentro antes de editar. Un solo escritor por worktree;
  los subagentes en paralelo solo leen.
- Al integrar: `fetch`, rebase sobre `origin/main`, verificación, merge fast-forward, publicar y retirar
  worktree y rama.

## Gate de verificación

- Gate rápido, obligatorio en cada unidad: `bundle exec rake test`
- CI en `.github/workflows/ci.yml` (Ubuntu, macOS, Windows y MySQL 8). El run verde sobre la rama de
  integración es parte del gate.
- MySQL real: con `MYSQL_INTEGRATION=1` y una base disponible; si no hay base, los tests se omiten y se
  registra esa omisión.
- Un gate fallido bloquea la integración y la publicación. Sin `--no-verify` ni saltos de hooks.
- No hay E2E: no hay interfaz de usuario.

## Seguridad

- Sin secretos, cadenas de conexión ni credenciales en el repositorio.
- Mantener el mínimo privilegio: raíces de archivos permitidas, SQL de solo lectura y sin shell
  interpolado.
- No ampliar el alcance de las herramientas sin pruebas que cubran el rechazo de rutas y argumentos
  fuera de política.

## Puertas de aprobación

- Publicar, cambiar visibilidad o reescribir historial requiere aprobación explícita en el momento.
