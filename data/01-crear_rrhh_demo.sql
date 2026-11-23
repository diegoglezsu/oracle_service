-- Crear las tablas y vistas ficticias en el esquema activo.
-- Ejecutar una sola vez en DBeaver como script SQL (Alt+X).
-- La cuenta requiere permiso para crear tablas y vistas y cuota en el tablespace.
-- Si existe parte de la estructura, ejecutar solo los CREATE que falten.
-- Después, ejecutar cargar_rrhh_demo.sql en el mismo esquema.

CREATE TABLE demo_rh_departamentos (
    id_departamento NUMBER(4) CONSTRAINT demo_rh_departamentos_pk PRIMARY KEY,
    codigo_departamento VARCHAR2(10 CHAR) NOT NULL CONSTRAINT demo_rh_dep_codigo_uk UNIQUE,
    nombre_departamento VARCHAR2(80 CHAR) NOT NULL
);

CREATE TABLE demo_perm_lic_aceptados (
    id_solicitud NUMBER(8) CONSTRAINT demo_perm_lic_aceptados_pk PRIMARY KEY,
    id_empleado NUMBER(8) NOT NULL,
    id_departamento NUMBER(4) NOT NULL CONSTRAINT demo_perm_lic_dep_fk
        REFERENCES demo_rh_departamentos(id_departamento),
    tipo VARCHAR2(25 CHAR) NOT NULL,
    fecha_solicitud DATE NOT NULL,
    fecha_aceptacion DATE NOT NULL,
    fecha_inicio DATE NOT NULL,
    fecha_fin DATE NOT NULL,
    CONSTRAINT demo_perm_lic_fechas_ck CHECK (
        fecha_solicitud <= fecha_aceptacion AND fecha_aceptacion <= fecha_inicio
        AND fecha_inicio <= fecha_fin
    )
);

CREATE VIEW demo_sln_rh_departamentos AS
SELECT id_departamento, codigo_departamento, nombre_departamento
FROM demo_rh_departamentos;

CREATE VIEW demo_sln_perm_lic_aceptados AS
SELECT id_solicitud, id_empleado, id_departamento, tipo,
       fecha_solicitud, fecha_aceptacion, fecha_inicio, fecha_fin,
       fecha_fin - fecha_inicio + 1 AS dias_naturales
FROM demo_perm_lic_aceptados;

-- Opcional, solo para un esquema aislado donde los nombres originales estén libres.
-- CREATE VIEW sln_rh_departamentos AS SELECT * FROM demo_sln_rh_departamentos;
-- CREATE VIEW sln_perm_lic_aceptados AS SELECT * FROM demo_sln_perm_lic_aceptados;
