# AGENTS.md — mcp-server

Reglas para agentes que trabajan en este repositorio. Complementa las instrucciones globales.

## Alcance

Servidor MCP Ruby de solo lectura: raíces de archivos, Git y SQL opcional de MySQL. Es una referencia
independiente; no se integra en otros repositorios ni en la plantilla de proyectos.

## Ramas

- `main` es la única rama permanente y la única que se publica.
- Ramas cortas: `feat/<slug>`, `fix/<slug>`, `docs/<slug>` o `chore/<slug>`, en ASCII.

## Gate de verificación

- Gate rápido, obligatorio en cada unidad: `bundle exec rake test`
- CI en `.github/workflows/ci.yml` (Ubuntu, macOS, Windows y MySQL 8).
- MySQL real: con `MYSQL_INTEGRATION=1` y una base disponible; si no hay base, los tests se omiten y se
  registra esa omisión.
- No hay E2E: no hay interfaz de usuario.

## Seguridad

- Sin secretos, cadenas de conexión ni credenciales en el repositorio.
- Mantener el mínimo privilegio: raíces de archivos permitidas, SQL de solo lectura y sin shell
  interpolado.
- No ampliar el alcance de las herramientas sin pruebas que cubran el rechazo de rutas y argumentos
  fuera de política.
