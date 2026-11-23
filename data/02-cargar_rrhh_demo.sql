-- Cargar 8 departamentos y 120 solicitudes ficticias en el esquema activo.
-- Ejecutar primero crear_rrhh_demo.sql si las tablas y vistas aún no existen.
-- En DBeaver, ejecutar como script SQL (Alt+X). La carga se puede repetir.

MERGE INTO demo_rh_departamentos destino
USING (
    SELECT 1 AS id_departamento, 'RRHH' AS codigo, 'Recursos Humanos' AS nombre FROM dual
    UNION ALL SELECT 2, 'ATC', 'Atención Ciudadana' FROM dual
    UNION ALL SELECT 3, 'INF', 'Informática' FROM dual
    UNION ALL SELECT 4, 'CUL', 'Cultura' FROM dual
    UNION ALL SELECT 5, 'URB', 'Urbanismo' FROM dual
    UNION ALL SELECT 6, 'MOV', 'Movilidad' FROM dual
    UNION ALL SELECT 7, 'MAN', 'Mantenimiento' FROM dual
    UNION ALL SELECT 8, 'SS', 'Servicios Sociales' FROM dual
) origen ON (destino.id_departamento = origen.id_departamento)
WHEN NOT MATCHED THEN INSERT (id_departamento, codigo_departamento, nombre_departamento)
    VALUES (origen.id_departamento, origen.codigo, origen.nombre);

MERGE INTO demo_perm_lic_aceptados destino
USING (
    WITH solicitudes AS (
        SELECT LEVEL AS id_solicitud,
               MOD(LEVEL - 1, 48) + 1 AS numero_empleado,
               MOD(LEVEL - 1 + FLOOR((LEVEL - 1) / 8), 4) AS clase,
               DATE '2026-01-12' + 2 * (LEVEL - 1) AS fecha_inicio
        FROM dual CONNECT BY LEVEL <= 120
    )
    SELECT id_solicitud,
           1000 + numero_empleado AS id_empleado,
           MOD(numero_empleado - 1, 8) + 1 AS id_departamento,
           CASE clase
               WHEN 0 THEN 'VACACIONES'
               WHEN 1 THEN 'ASUNTOS_PROPIOS'
               WHEN 2 THEN 'PERMISO_RETRIBUIDO'
               ELSE 'LICENCIA_NO_RETRIBUIDA'
           END AS tipo,
           fecha_inicio - 10 - MOD(id_solicitud, 11) AS fecha_solicitud,
           fecha_inicio - 1 - MOD(id_solicitud, 7) AS fecha_aceptacion,
           fecha_inicio,
           fecha_inicio + CASE clase
               WHEN 0 THEN 4 + MOD(id_solicitud, 6)
               WHEN 1 THEN 0
               WHEN 2 THEN MOD(id_solicitud, 3)
               ELSE 9 + MOD(id_solicitud, 12)
           END AS fecha_fin
    FROM solicitudes
) origen ON (destino.id_solicitud = origen.id_solicitud)
WHEN NOT MATCHED THEN INSERT (
    id_solicitud, id_empleado, id_departamento, tipo,
    fecha_solicitud, fecha_aceptacion, fecha_inicio, fecha_fin
) VALUES (
    origen.id_solicitud, origen.id_empleado, origen.id_departamento, origen.tipo,
    origen.fecha_solicitud, origen.fecha_aceptacion, origen.fecha_inicio, origen.fecha_fin
);

COMMIT;

-- Devuelve 8 departamentos con 15 solicitudes cada uno.
SELECT d.id_departamento AS id,
       d.nombre_departamento AS name,
       TO_CHAR(COUNT(p.id_solicitud), 'FM999999990') AS value
FROM demo_sln_rh_departamentos d
LEFT JOIN demo_sln_perm_lic_aceptados p ON p.id_departamento = d.id_departamento
GROUP BY d.id_departamento, d.nombre_departamento
ORDER BY d.id_departamento;
