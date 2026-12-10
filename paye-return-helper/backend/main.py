from contextlib import asynccontextmanager
from decimal import Decimal
import os
from pathlib import Path
from typing import Any

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from pydantic import BaseModel

import database
from tax_calculator import calculate_paye, format_breakdown
from validation import (
    validate_full_name,
    validate_kra_pin,
    validate_month,
    validate_status_filter,
)


class ApiError(Exception):
    def __init__(
        self,
        status_code: int,
        code: str,
        message: str,
        details: dict[str, str] | None = None,
    ):
        self.status_code = status_code
        self.code = code
        self.message = message
        self.details = details or {}


class CalculateRequest(BaseModel):
    gross_salary: Decimal | int | float | str


class ReturnPayload(BaseModel):
    full_name: str | None = None
    kra_pin: str | None = None
    month: str | None = None
    gross_salary: Decimal | int | float | str | None = None


def get_db_path() -> Path:
    custom_path = os.getenv("DATABASE_PATH")
    if custom_path:
        return Path(custom_path)
    return database.DEFAULT_DB_PATH


@asynccontextmanager
async def lifespan(_app: FastAPI):
    database.init_db(get_db_path())
    yield


app = FastAPI(title="Etaxfiler PAYE Return Helper API", lifespan=lifespan)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.exception_handler(ApiError)
async def handle_api_error(_request: Request, exc: ApiError) -> JSONResponse:
    return JSONResponse(
        status_code=exc.status_code,
        content={
            "error": {
                "code": exc.code,
                "message": exc.message,
                "details": exc.details,
            }
        },
    )


@app.exception_handler(RequestValidationError)
async def handle_request_validation_error(
    _request: Request, exc: RequestValidationError
) -> JSONResponse:
    details: dict[str, str] = {}
    for err in exc.errors():
        field = ".".join(str(part) for part in err.get("loc", []) if part != "body")
        details[field or "request"] = err.get("msg", "Invalid value.")
    return JSONResponse(
        status_code=422,
        content={
            "error": {
                "code": "VALIDATION_ERROR",
                "message": "Invalid request payload.",
                "details": details,
            }
        },
    )


def _validate_and_prepare_return(payload: ReturnPayload) -> dict[str, Any]:
    errors: dict[str, str] = {}
    cleaned: dict[str, Any] = {}

    try:
        cleaned["full_name"] = validate_full_name(payload.full_name)
    except ValueError as exc:
        errors["full_name"] = str(exc)

    try:
        cleaned["kra_pin"] = validate_kra_pin(payload.kra_pin)
    except ValueError as exc:
        errors["kra_pin"] = str(exc)

    try:
        cleaned["month"] = validate_month(payload.month)
    except ValueError as exc:
        errors["month"] = str(exc)

    gross_value = payload.gross_salary
    if isinstance(gross_value, str) and not gross_value.strip():
        gross_value = None

    if gross_value is not None:
        try:
            breakdown = format_breakdown(calculate_paye(gross_value))
            cleaned.update(breakdown)
        except ValueError as exc:
            errors["gross_salary"] = str(exc)
    else:
        for field in (
            "gross_salary",
            "nssf",
            "shif",
            "housing_levy",
            "taxable_pay",
            "tax_before_relief",
            "personal_relief",
            "paye",
        ):
            cleaned[field] = None

    if errors:
        raise ApiError(
            status_code=422,
            code="VALIDATION_ERROR",
            message="Please fix the highlighted fields.",
            details=errors,
        )
    return cleaned


@app.get("/health")
def health_check() -> dict[str, str]:
    return {"status": "ok"}


@app.post("/calculate")
def calculate_endpoint(payload: CalculateRequest) -> dict[str, str]:
    try:
        breakdown = calculate_paye(payload.gross_salary)
    except ValueError as exc:
        raise ApiError(
            status_code=422,
            code="VALIDATION_ERROR",
            message=str(exc),
            details={"gross_salary": str(exc)},
        ) from exc
    return format_breakdown(breakdown)


@app.post("/returns", status_code=201)
def create_return_endpoint(payload: ReturnPayload) -> dict[str, Any]:
    prepared = _validate_and_prepare_return(payload)
    return database.create_return(prepared, db_path=get_db_path())


@app.get("/returns")
def list_returns_endpoint(
    status: str | None = None,
    search: str | None = None,
) -> dict[str, list[dict[str, Any]]]:
    normalized_status = None
    if status is not None and status.strip():
        try:
            normalized_status = validate_status_filter(status)
        except ValueError as exc:
            raise ApiError(
                status_code=400,
                code="INVALID_FILTER",
                message=str(exc),
                details={"status": str(exc)},
            ) from exc

    items = database.list_returns(
        status=normalized_status,
        search=search,
        db_path=get_db_path(),
    )
    return {"items": items}


@app.get("/returns/{return_id}")
def get_return_endpoint(return_id: int) -> dict[str, Any]:
    item = database.get_return(return_id, db_path=get_db_path())
    if item is None:
        raise ApiError(
            status_code=404,
            code="NOT_FOUND",
            message="Return not found.",
        )
    return item


@app.put("/returns/{return_id}")
def update_return_endpoint(return_id: int, payload: ReturnPayload) -> dict[str, Any]:
    db_path = get_db_path()
    existing = database.get_return(return_id, db_path=db_path)
    if existing is None:
        raise ApiError(
            status_code=404,
            code="NOT_FOUND",
            message="Return not found.",
        )
    if existing["status"] == "SUBMITTED":
        raise ApiError(
            status_code=409,
            code="RETURN_SUBMITTED",
            message="Submitted returns are read-only and cannot be edited.",
        )

    prepared = _validate_and_prepare_return(payload)
    updated = database.update_return(return_id, prepared, db_path=db_path)
    return updated


@app.post("/returns/{return_id}/submit")
def submit_return_endpoint(return_id: int) -> dict[str, Any]:
    db_path = get_db_path()
    existing = database.get_return(return_id, db_path=db_path)
    if existing is None:
        raise ApiError(
            status_code=404,
            code="NOT_FOUND",
            message="Return not found.",
        )
    if existing["status"] == "SUBMITTED":
        raise ApiError(
            status_code=409,
            code="RETURN_ALREADY_SUBMITTED",
            message="This return has already been submitted.",
        )

    if existing["gross_salary"] is None:
        raise ApiError(
            status_code=422,
            code="INCOMPLETE_RETURN",
            message="Monthly gross salary is required before submitting.",
            details={"gross_salary": "Enter a monthly gross salary before submitting."},
        )

    # Recalculate on the server as the source of truth before locking the return.
    breakdown = format_breakdown(calculate_paye(existing["gross_salary"]))
    return database.submit_return(return_id, breakdown, db_path=db_path)


@app.delete("/returns/{return_id}")
def delete_return_endpoint(return_id: int) -> dict[str, Any]:
    db_path = get_db_path()
    existing = database.get_return(return_id, db_path=db_path)
    if existing is None:
        raise ApiError(
            status_code=404,
            code="NOT_FOUND",
            message="Return not found.",
        )
    if existing["status"] == "SUBMITTED":
        raise ApiError(
            status_code=409,
            code="RETURN_SUBMITTED",
            message="Submitted returns cannot be deleted.",
        )

    database.delete_return(return_id, db_path=db_path)
    return {"deleted": True, "id": return_id}
