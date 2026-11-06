from typing import Annotated

import jwt

from fastapi import Depends, HTTPException
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from . import config

bearer_scheme = HTTPBearer(auto_error=False)


def require_context_access(
    credentials: Annotated[HTTPAuthorizationCredentials | None, Depends(bearer_scheme)],
) -> dict:
    if credentials is None:
        raise HTTPException(401, "Missing bearer token.")
    try:
        user = jwt.decode(
            credentials.credentials,
            config.JWT_SECRET,
            algorithms=["HS256"],
            options={"require": ["sub", "iat", "exp", "jti", "role", "contexts"]},
        )
        if not 0 < int(user["sub"]) <= 2**63 - 1:
            raise ValueError("Invalid user identifier.")
        if user["role"] not in {"admin", "usuario"}:
            raise ValueError("Invalid user role.")
        if not isinstance(user["contexts"], list) or not all(isinstance(context, str) for context in user["contexts"]):
            raise ValueError("Invalid context assignments.")
    except (jwt.InvalidTokenError, ValueError, TypeError):
        raise HTTPException(401, "Invalid or expired token.") from None
    if user["role"] != "admin" and config.CONTEXT_ID not in user["contexts"]:
        raise HTTPException(403, "You do not have access to this context.")
    return user
