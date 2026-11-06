import os

CONTEXT_ID = "oracle_db"
JWT_SECRET = os.getenv("BACKEND_JWT_SECRET", "")
if len(JWT_SECRET.encode("utf-8")) < 32:
    raise ValueError("Set BACKEND_JWT_SECRET to the backend's signing key (at least 32 bytes).")
ORACLE_USER = os.getenv("ORACLE_USER", "")
ORACLE_PASSWORD = os.getenv("ORACLE_PASSWORD", "")
ORACLE_DSN = os.getenv("ORACLE_DSN", "")

if any((ORACLE_USER, ORACLE_PASSWORD, ORACLE_DSN)) and not all((ORACLE_USER, ORACLE_PASSWORD, ORACLE_DSN)):
    raise ValueError("Set ORACLE_USER, ORACLE_PASSWORD and ORACLE_DSN together.")

MODE = "oracle" if ORACLE_DSN else "demo"
