from datetime import datetime, timezone
from pathlib import Path
import sqlite3

DEFAULT_DB_PATH = Path(__file__).parent / "paye_returns.db"


def utc_now() -> str:
    return datetime.now(timezone.utc).replace(microsecond=0).isoformat()


def get_connection(db_path: Path = DEFAULT_DB_PATH) -> sqlite3.Connection:
    conn = sqlite3.connect(db_path)
    conn.row_factory = sqlite3.Row
    return conn


def init_db(db_path: Path = DEFAULT_DB_PATH) -> None:
    with get_connection(db_path) as conn:
        conn.execute(
            """
            CREATE TABLE IF NOT EXISTS returns (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                full_name TEXT NOT NULL,
                kra_pin TEXT NOT NULL,
                month TEXT NOT NULL,
                gross_salary TEXT,
                nssf TEXT,
                shif TEXT,
                housing_levy TEXT,
                taxable_pay TEXT,
                tax_before_relief TEXT,
                personal_relief TEXT,
                paye TEXT,
                status TEXT NOT NULL DEFAULT 'DRAFT',
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL,
                submitted_at TEXT
            )
            """
        )


def _row_to_dict(row: sqlite3.Row | None) -> dict | None:
    if row is None:
        return None
    return dict(row)


def create_return(data: dict, db_path: Path = DEFAULT_DB_PATH) -> dict:
    now = utc_now()
    with get_connection(db_path) as conn:
        cursor = conn.execute(
            """
            INSERT INTO returns (
                full_name, kra_pin, month,
                gross_salary, nssf, shif, housing_levy,
                taxable_pay, tax_before_relief, personal_relief, paye,
                status, created_at, updated_at, submitted_at
            )
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'DRAFT', ?, ?, NULL)
            """,
            (
                data["full_name"],
                data["kra_pin"],
                data["month"],
                data.get("gross_salary"),
                data.get("nssf"),
                data.get("shif"),
                data.get("housing_levy"),
                data.get("taxable_pay"),
                data.get("tax_before_relief"),
                data.get("personal_relief"),
                data.get("paye"),
                now,
                now,
            ),
        )
        new_id = cursor.lastrowid
        row = conn.execute("SELECT * FROM returns WHERE id = ?", (new_id,)).fetchone()
        return dict(row)


def get_return(return_id: int, db_path: Path = DEFAULT_DB_PATH) -> dict | None:
    with get_connection(db_path) as conn:
        row = conn.execute("SELECT * FROM returns WHERE id = ?", (return_id,)).fetchone()
        return _row_to_dict(row)


def list_returns(
    status: str | None = None,
    search: str | None = None,
    db_path: Path = DEFAULT_DB_PATH,
) -> list[dict]:
    query = "SELECT * FROM returns WHERE 1=1"
    params: list[str] = []

    if status:
        query += " AND status = ?"
        params.append(status)

    if search and search.strip():
        pattern = f"%{search.strip()}%"
        query += " AND (LOWER(full_name) LIKE LOWER(?) OR LOWER(kra_pin) LIKE LOWER(?))"
        params.extend([pattern, pattern])

    query += " ORDER BY updated_at DESC, id DESC"

    with get_connection(db_path) as conn:
        rows = conn.execute(query, params).fetchall()
        return [dict(row) for row in rows]


def update_return(return_id: int, data: dict, db_path: Path = DEFAULT_DB_PATH) -> dict | None:
    now = utc_now()
    with get_connection(db_path) as conn:
        conn.execute(
            """
            UPDATE returns
            SET full_name = ?,
                kra_pin = ?,
                month = ?,
                gross_salary = ?,
                nssf = ?,
                shif = ?,
                housing_levy = ?,
                taxable_pay = ?,
                tax_before_relief = ?,
                personal_relief = ?,
                paye = ?,
                updated_at = ?
            WHERE id = ?
            """,
            (
                data["full_name"],
                data["kra_pin"],
                data["month"],
                data.get("gross_salary"),
                data.get("nssf"),
                data.get("shif"),
                data.get("housing_levy"),
                data.get("taxable_pay"),
                data.get("tax_before_relief"),
                data.get("personal_relief"),
                data.get("paye"),
                now,
                return_id,
            ),
        )
        row = conn.execute("SELECT * FROM returns WHERE id = ?", (return_id,)).fetchone()
        return _row_to_dict(row)


def submit_return(return_id: int, breakdown: dict[str, str], db_path: Path = DEFAULT_DB_PATH) -> dict | None:
    now = utc_now()
    with get_connection(db_path) as conn:
        conn.execute(
            """
            UPDATE returns
            SET gross_salary = ?,
                nssf = ?,
                shif = ?,
                housing_levy = ?,
                taxable_pay = ?,
                tax_before_relief = ?,
                personal_relief = ?,
                paye = ?,
                status = 'SUBMITTED',
                updated_at = ?,
                submitted_at = ?
            WHERE id = ?
            """,
            (
                breakdown["gross_salary"],
                breakdown["nssf"],
                breakdown["shif"],
                breakdown["housing_levy"],
                breakdown["taxable_pay"],
                breakdown["tax_before_relief"],
                breakdown["personal_relief"],
                breakdown["paye"],
                now,
                now,
                return_id,
            ),
        )
        row = conn.execute("SELECT * FROM returns WHERE id = ?", (return_id,)).fetchone()
        return _row_to_dict(row)


def delete_return(return_id: int, db_path: Path = DEFAULT_DB_PATH) -> bool:
    with get_connection(db_path) as conn:
        cursor = conn.execute("DELETE FROM returns WHERE id = ?", (return_id,))
        return cursor.rowcount > 0
