from datetime import date
import logging
import oracledb
from typing import Literal

from fastapi import Depends, FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field

from .auth import require_context_access
from . import config

logger = logging.getLogger(__name__)


class ExampleItem(BaseModel):
    id: int
    name: str
    value: str


class OracleExampleResponse(BaseModel):
    context_id: str
    source: Literal["demo", "oracle"]
    items: list[ExampleItem]


app = FastAPI(title="Base de datos corporativa", version="0.1.0")
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["GET", "POST", "PUT", "DELETE", "OPTIONS"],
    allow_headers=["Authorization", "Content-Type"],
)


@app.get(
    "/api/v1/example", response_model=OracleExampleResponse,
    dependencies=[Depends(require_context_access)],
)
def get_example() -> OracleExampleResponse:
    try:
        if config.MODE == "demo":
            return OracleExampleResponse(
                context_id=config.CONTEXT_ID, source=config.MODE,
                items=[{"id": 1, "name": "Esquema de ejemplo", "value": "DEMO"}],
            )

        with oracledb.connect(
            user=config.ORACLE_USER,
            password=config.ORACLE_PASSWORD,
            dsn=config.ORACLE_DSN,
            tcp_connect_timeout=5,
        ) as connection:
            connection.call_timeout = 10_000
            with connection.cursor() as cursor:
                cursor.execute("""
                    SELECT 1 AS id, 'Esquema conectado' AS name,
                        SYS_CONTEXT('USERENV', 'CURRENT_SCHEMA') AS value
                    FROM dual
                """)
                return OracleExampleResponse(
                    context_id=config.CONTEXT_ID, source=config.MODE,
                    items=[dict(zip(("id", "name", "value"), row)) for row in cursor.fetchall()],
                )
    except Exception:
        # Do not expose credentials, DSNs or driver errors in responses or logs.
        logger.error("Oracle example query failed.")
        raise HTTPException(503, "The example data source is unavailable.") from None


class FiltrosBusquedaOracle(BaseModel):
    codigo_departamento: str | None = Field(default=None, max_length=10)
    tipo: str | None = Field(default=None, max_length=25)
    fecha_inicio_desde: date | None = None
    fecha_inicio_hasta: date | None = None


class PermisoOracle(BaseModel):
    id_solicitud: int
    codigo_departamento: str
    departamento: str
    tipo: str
    fecha_inicio: date
    fecha_fin: date


class ResultadoBusquedaOracle(BaseModel):
    context_id: str
    source: Literal["demo", "oracle"]
    items: list[PermisoOracle]
    truncado: bool


PERMISOS_DEMO = (
    PermisoOracle(
        id_solicitud=2,
        codigo_departamento="ATC",
        departamento="Atención Ciudadana",
        tipo="ASUNTOS_PROPIOS",
        fecha_inicio=date(2026, 1, 14),
        fecha_fin=date(2026, 1, 14),
    ),
    PermisoOracle(
        id_solicitud=1,
        codigo_departamento="RRHH",
        departamento="Recursos Humanos",
        tipo="VACACIONES",
        fecha_inicio=date(2026, 1, 12),
        fecha_fin=date(2026, 1, 17),
    ),
)

LIMITE_BUSQUEDA = 100

SQL_BUSQUEDA_PERMISOS = """
    SELECT id_solicitud, codigo_departamento, nombre_departamento,
           tipo, fecha_inicio, fecha_fin
    FROM (
        SELECT p.id_solicitud, d.codigo_departamento, d.nombre_departamento,
               p.tipo, p.fecha_inicio, p.fecha_fin
        FROM demo_sln_perm_lic_aceptados p
        JOIN demo_sln_rh_departamentos d
          ON d.id_departamento = p.id_departamento
        WHERE (:departamento IS NULL OR d.codigo_departamento = :departamento)
          AND (:tipo IS NULL OR p.tipo = :tipo)
          AND (:desde IS NULL OR p.fecha_inicio >= TO_DATE(:desde, 'YYYY-MM-DD'))
          AND (:hasta IS NULL OR TRUNC(p.fecha_inicio) <= TO_DATE(:hasta, 'YYYY-MM-DD'))
        ORDER BY p.fecha_inicio DESC, p.id_solicitud DESC
    )
    WHERE ROWNUM <= :limite
    ORDER BY fecha_inicio DESC, id_solicitud DESC
"""


@app.post(
    "/api/v1/permiso/buscar",
    response_model=ResultadoBusquedaOracle,
    dependencies=[Depends(require_context_access)],
)
def buscar_permisos(filtros: FiltrosBusquedaOracle) -> ResultadoBusquedaOracle:
    departamento = (filtros.codigo_departamento or "").strip().upper() or None
    tipo = (filtros.tipo or "").strip().upper() or None
    desde = filtros.fecha_inicio_desde
    hasta = filtros.fecha_inicio_hasta

    if desde is not None and hasta is not None and desde > hasta:
        raise HTTPException(
            status_code=422,
            detail="La fecha «desde» debe ser anterior o igual a la fecha «hasta».",
        )

    if config.MODE == "demo":
        items = [
            permiso
            for permiso in PERMISOS_DEMO
            if (departamento is None or permiso.codigo_departamento == departamento)
            and (tipo is None or permiso.tipo == tipo)
            and (desde is None or permiso.fecha_inicio >= desde)
            and (hasta is None or permiso.fecha_inicio <= hasta)
        ]
    else:
        try:
            with oracledb.connect(
                user=config.ORACLE_USER,
                password=config.ORACLE_PASSWORD,
                dsn=config.ORACLE_DSN,
                tcp_connect_timeout=5,
            ) as conexion:
                conexion.call_timeout = 10_000
                with conexion.cursor() as cursor:
                    cursor.execute(
                        SQL_BUSQUEDA_PERMISOS,
                        {
                            "departamento": departamento,
                            "tipo": tipo,
                            "desde": desde.isoformat() if desde else None,
                            "hasta": hasta.isoformat() if hasta else None,
                            "limite": LIMITE_BUSQUEDA + 1,
                        },
                    )
                    items = [
                        PermisoOracle(
                            id_solicitud=id_solicitud,
                            codigo_departamento=codigo,
                            departamento=nombre,
                            tipo=tipo_permiso,
                            fecha_inicio=inicio.date(),
                            fecha_fin=fin.date(),
                        )
                        for id_solicitud, codigo, nombre, tipo_permiso, inicio, fin
                        in cursor
                    ]
        except oracledb.Error:
            logger.error("Ha fallado la búsqueda de permisos en Oracle.")
            raise HTTPException(
                status_code=503,
                detail="La fuente de datos de Oracle no está disponible.",
            ) from None

    return ResultadoBusquedaOracle(
        context_id=config.CONTEXT_ID,
        source=config.MODE,
        items=items[:LIMITE_BUSQUEDA],
        truncado=len(items) > LIMITE_BUSQUEDA,
    )