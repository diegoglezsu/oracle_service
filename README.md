# Servicio Oracle

API FastAPI del contexto `oracle_db` del portal AytoGJN. Expone una consulta de ejemplo para comprobar el acceso de un usuario al contexto y, cuando se configura Oracle, verificar la conexión y conocer el esquema activo.

## Consulta de ejemplo

`GET /api/v1/example` devuelve `context_id`, el origen de la respuesta en `source` y una lista `items` con los campos `id`, `name` y `value`.

| Modo | Configuración | Respuesta |
| --- | --- | --- |
| Demo | `ORACLE_USER`, `ORACLE_PASSWORD` y `ORACLE_DSN` vacíos | Devuelve un registro fijo con el valor `DEMO`. |
| Oracle | Las tres variables de conexión están configuradas | Consulta `DUAL` y devuelve el nombre del esquema activo mediante `SYS_CONTEXT`. |

En ambos modos se requiere un token Bearer emitido por el backend del portal. El acceso está disponible para administradores y para usuarios con el contexto `oracle_db` asignado. La API devuelve `401` si falta el token o es inválido, `403` si el usuario carece de acceso y `503` si la fuente de datos no está disponible.

## Arranque con Docker

Desde la raíz de este repositorio, copia `.env.example` a `.env`. Usa el mismo `BACKEND_JWT_SECRET` que el backend del portal, con al menos 32 bytes. Completa las tres variables de Oracle o déjalas vacías para el modo demo.

```powershell
docker build -t oracle-service .
docker run --rm --env-file .env -p 8000:8000 oracle-service
```

La documentación interactiva está en [Swagger UI](http://localhost:8000/docs). Para probar la consulta, pulsa **Authorize** e introduce un token del portal.

## Datos de demostración

Para preparar un esquema de pruebas en Oracle, ejecuta [01-crear_rrhh_demo.sql](data/01-crear_rrhh_demo.sql) y después [02-cargar_rrhh_demo.sql](data/02-cargar_rrhh_demo.sql). Los scripts crean y cargan tablas de departamentos y permisos de RR. HH. La consulta de ejemplo usa `DUAL` y funciona sin instalar esas tablas.
