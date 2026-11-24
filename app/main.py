import logging
import oracledb
from typing import Literal

from fastapi import Depends, FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel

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
