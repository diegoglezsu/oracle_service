-- Datos ficticios de una red de bibliotecas municipales.
-- Abrir una sesión nueva con la cuenta ORACLE_USER. En DBeaver u otro cliente JDBC,
-- seleccionar desde DECLARE hasta END; (incluido) y ejecutar como una sola sentencia.
-- En SQL*Plus o SQLcl, pegar el bloque y escribir / en la línea siguiente para enviarlo.
-- Usar un cliente UTF-8. Se requiere CREATE TABLE, CREATE VIEW y cuota de espacio.
-- Se pueden repetir las inserciones sin duplicar identificadores.

DECLARE
    PROCEDURE crear_tabla(nombre_tabla VARCHAR2, sentencia VARCHAR2) IS
        tablas_encontradas PLS_INTEGER;
    BEGIN
        SELECT COUNT(*) INTO tablas_encontradas
        FROM user_tables
        WHERE table_name = nombre_tabla;

        IF tablas_encontradas = 0 THEN
            EXECUTE IMMEDIATE sentencia;
        END IF;
    END;
BEGIN
    crear_tabla('DEMO_BIB_SEDES', q'[
        CREATE TABLE demo_bib_sedes (
            id NUMBER(4) CONSTRAINT demo_bib_sedes_pk PRIMARY KEY,
            nombre VARCHAR2(80 CHAR) NOT NULL
        )
    ]');

    crear_tabla('DEMO_BIB_TITULOS', q'[
        CREATE TABLE demo_bib_titulos (
            id NUMBER(8) CONSTRAINT demo_bib_titulos_pk PRIMARY KEY,
            titulo VARCHAR2(120 CHAR) NOT NULL,
            genero VARCHAR2(30 CHAR) NOT NULL,
            anio_publicacion NUMBER(4) NOT NULL
        )
    ]');

    crear_tabla('DEMO_BIB_EJEMPLARES', q'[
        CREATE TABLE demo_bib_ejemplares (
            id NUMBER(8) CONSTRAINT demo_bib_ejemplares_pk PRIMARY KEY,
            titulo_id NUMBER(8) NOT NULL CONSTRAINT demo_bib_eje_titulo_fk REFERENCES demo_bib_titulos(id),
            sede_id NUMBER(4) NOT NULL CONSTRAINT demo_bib_eje_sede_fk REFERENCES demo_bib_sedes(id)
        )
    ]');

    crear_tabla('DEMO_BIB_PRESTAMOS', q'[
        CREATE TABLE demo_bib_prestamos (
            id NUMBER(8) CONSTRAINT demo_bib_prestamos_pk PRIMARY KEY,
            ejemplar_id NUMBER(8) NOT NULL CONSTRAINT demo_bib_pre_eje_fk REFERENCES demo_bib_ejemplares(id),
            fecha_prestamo DATE NOT NULL,
            fecha_vencimiento DATE NOT NULL,
            fecha_devolucion DATE,
            CONSTRAINT demo_bib_pre_venc_ck CHECK (fecha_vencimiento > fecha_prestamo),
            CONSTRAINT demo_bib_pre_dev_ck CHECK (fecha_devolucion >= fecha_prestamo)
        )
    ]');

    EXECUTE IMMEDIATE q'[
        CREATE OR REPLACE VIEW demo_v_bib_catalogo AS
        SELECT titulo.id,
               titulo.titulo,
               titulo.genero,
               titulo.anio_publicacion,
               COUNT(ejemplar.id) AS ejemplares_totales,
               COUNT(ejemplar.id) - COUNT(activo.ejemplar_id) AS ejemplares_disponibles
        FROM demo_bib_titulos titulo
        LEFT JOIN demo_bib_ejemplares ejemplar ON ejemplar.titulo_id = titulo.id
        LEFT JOIN (
            SELECT DISTINCT ejemplar_id
            FROM demo_bib_prestamos
            WHERE fecha_devolucion IS NULL
        ) activo ON activo.ejemplar_id = ejemplar.id
        GROUP BY titulo.id, titulo.titulo, titulo.genero, titulo.anio_publicacion
    ]';

    EXECUTE IMMEDIATE q'[
        MERGE INTO demo_bib_sedes destino
        USING (
            SELECT 1 AS id, 'Biblioteca del Parque' AS nombre FROM dual
            UNION ALL SELECT 2, 'Biblioteca de la Estación' FROM dual
            UNION ALL SELECT 3, 'Biblioteca de la Colina' FROM dual
            UNION ALL SELECT 4, 'Biblioteca del Puerto' FROM dual
            UNION ALL SELECT 5, 'Biblioteca de la Plaza' FROM dual
            UNION ALL SELECT 6, 'Biblioteca del Pinar' FROM dual
            UNION ALL SELECT 7, 'Biblioteca del Río' FROM dual
            UNION ALL SELECT 8, 'Biblioteca del Mercado' FROM dual
        ) origen ON (destino.id = origen.id)
        WHEN NOT MATCHED THEN INSERT (id, nombre) VALUES (origen.id, origen.nombre)
    ]';

    EXECUTE IMMEDIATE q'[
        MERGE INTO demo_bib_titulos destino
        USING (
            WITH titulos AS (
                SELECT LEVEL AS id, MOD(LEVEL - 1, 6) AS categoria
                FROM dual CONNECT BY LEVEL <= 360
            )
            SELECT id,
                   CASE categoria
                       WHEN 0 THEN 'Crónicas de la ciudad'
                       WHEN 1 THEN 'Cuadernos del litoral'
                       WHEN 2 THEN 'Los viajes de la cometa'
                       WHEN 3 THEN 'Historias desde el andén'
                       WHEN 4 THEN 'Preguntas sobre el universo'
                       ELSE 'Taller de ideas'
                   END || ' - volumen ' || TO_CHAR(CEIL(id / 6), 'FM00') AS titulo,
                   CASE categoria
                       WHEN 0 THEN 'Historia local'
                       WHEN 1 THEN 'Naturaleza'
                       WHEN 2 THEN 'Infantil'
                       WHEN 3 THEN 'Narrativa'
                       WHEN 4 THEN 'Divulgación científica'
                       ELSE 'Arte y manualidades'
                   END AS genero,
                   1985 + MOD(id * 17, 38) AS anio_publicacion
            FROM titulos
        ) origen ON (destino.id = origen.id)
        WHEN NOT MATCHED THEN INSERT (id, titulo, genero, anio_publicacion)
            VALUES (origen.id, origen.titulo, origen.genero, origen.anio_publicacion)
    ]';

    EXECUTE IMMEDIATE q'[
        MERGE INTO demo_bib_ejemplares destino
        USING (
            SELECT LEVEL AS id,
                   CEIL(LEVEL / 3) AS titulo_id,
                   MOD(CEIL(LEVEL / 3) - 1 + 3 * MOD(LEVEL - 1, 3), 8) + 1 AS sede_id
            FROM dual CONNECT BY LEVEL <= 1080
        ) origen ON (destino.id = origen.id)
        WHEN NOT MATCHED THEN INSERT (id, titulo_id, sede_id)
            VALUES (origen.id, origen.titulo_id, origen.sede_id)
    ]';

    -- Los préstamos representan una instantánea al 31/10/2026.
    -- Cada ejemplar tiene tres préstamos históricos y uno reciente, que puede seguir abierto.
    EXECUTE IMMEDIATE q'[
        MERGE INTO demo_bib_prestamos destino
        USING (
            WITH prestamos AS (
                SELECT LEVEL AS id,
                       CEIL(LEVEL / 4) AS ejemplar_id,
                       MOD(LEVEL - 1, 4) AS turno
                FROM dual CONNECT BY LEVEL <= 4320
            ), fechas AS (
                SELECT id, ejemplar_id, turno,
                       CASE turno
                           WHEN 0 THEN DATE '2023-01-01' + MOD(ejemplar_id * 13, 300)
                           WHEN 1 THEN DATE '2024-01-01' + MOD(ejemplar_id * 31, 300)
                           WHEN 2 THEN DATE '2025-01-01' + MOD(ejemplar_id * 23, 300)
                           ELSE DATE '2026-08-01' + MOD(ejemplar_id * 17, 92)
                       END AS fecha_prestamo
                FROM prestamos
            )
            SELECT id, ejemplar_id, fecha_prestamo,
                   fecha_prestamo + 21 AS fecha_vencimiento,
                   CASE
                       WHEN turno < 3 THEN fecha_prestamo + 5 + MOD(id, 25)
                       WHEN MOD(ejemplar_id, 5) < 2
                           AND fecha_prestamo + 5 + MOD(id, 25) <= DATE '2026-10-31'
                           THEN fecha_prestamo + 5 + MOD(id, 25)
                   END AS fecha_devolucion
            FROM fechas
        ) origen ON (destino.id = origen.id)
        WHEN NOT MATCHED THEN INSERT (
            id, ejemplar_id, fecha_prestamo, fecha_vencimiento, fecha_devolucion
        ) VALUES (
            origen.id, origen.ejemplar_id, origen.fecha_prestamo, origen.fecha_vencimiento, origen.fecha_devolucion
        )
    ]';

    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END;

/* Consultas de comprobación para ejecutar por separado después de la carga.
-- Recuento esperado en un esquema nuevo: 8 sedes, 360 títulos, 1080 ejemplares y 4320 préstamos.
SELECT 'Sedes' AS entidad, COUNT(*) AS filas FROM demo_bib_sedes
UNION ALL SELECT 'Títulos', COUNT(*) FROM demo_bib_titulos
UNION ALL SELECT 'Ejemplares', COUNT(*) FROM demo_bib_ejemplares
UNION ALL SELECT 'Préstamos', COUNT(*) FROM demo_bib_prestamos;

-- Consulta con la forma id, name y value de GET /api/v1/example.
SELECT id, titulo AS name, TO_CHAR(ejemplares_disponibles, 'FM99999990') || ' disponibles' AS value
FROM demo_v_bib_catalogo
ORDER BY id
FETCH FIRST 20 ROWS ONLY;
*/
