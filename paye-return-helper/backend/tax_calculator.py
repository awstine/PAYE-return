from decimal import Decimal, InvalidOperation, ROUND_HALF_UP
import json
from pathlib import Path

TWO_PLACES = Decimal("0.01")
ZERO = Decimal("0.00")
DEFAULT_RULES_PATH = Path(__file__).parent / "tax_rules.json"


def round_money(value: Decimal) -> Decimal:
    # Python's default Decimal rounding is ROUND_HALF_EVEN; the spec requires half up.
    return value.quantize(TWO_PLACES, rounding=ROUND_HALF_UP)


def load_tax_rules(rules_path: Path = DEFAULT_RULES_PATH) -> dict:
    with rules_path.open("r", encoding="utf-8") as file:
        raw = json.load(file)

    bands = []
    for band in raw["tax_bands"]:
        bands.append(
            {
                "limit": Decimal(band["limit"]) if band["limit"] is not None else None,
                "rate": Decimal(band["rate"]),
            }
        )

    return {
        "nssf_rate": Decimal(raw["nssf_rate"]),
        "nssf_cap": Decimal(raw["nssf_cap"]),
        "shif_rate": Decimal(raw["shif_rate"]),
        "shif_min": Decimal(raw["shif_min"]),
        "housing_levy_rate": Decimal(raw["housing_levy_rate"]),
        "personal_relief": Decimal(raw["personal_relief"]),
        "tax_bands": bands,
    }


def to_decimal(value: Decimal | int | str) -> Decimal:
    if isinstance(value, bool):
        raise ValueError("Gross salary must be a number.")
    try:
        amount = value if isinstance(value, Decimal) else Decimal(str(value))
    except InvalidOperation as exc:
        raise ValueError("Gross salary must be a valid decimal number.") from exc

    if not amount.is_finite():
        raise ValueError("Gross salary must be a finite number.")
    if amount < ZERO:
        raise ValueError("Gross salary cannot be negative.")
    return round_money(amount)


def calculate_paye(
    gross_salary: Decimal | int | str,
    rules: dict | None = None,
) -> dict[str, Decimal]:
    active_rules = rules if rules is not None else load_tax_rules()
    gross = to_decimal(gross_salary)

    nssf = round_money(min(gross * active_rules["nssf_rate"], active_rules["nssf_cap"]))
    shif = round_money(max(gross * active_rules["shif_rate"], active_rules["shif_min"]))
    housing_levy = round_money(gross * active_rules["housing_levy_rate"])

    taxable_pay = max(ZERO, round_money(gross - nssf - shif - housing_levy))

    remaining = taxable_pay
    raw_tax = ZERO
    for band in active_rules["tax_bands"]:
        if remaining <= ZERO:
            break
        if band["limit"] is None:
            taxable_in_band = remaining
        else:
            taxable_in_band = min(remaining, band["limit"])
        raw_tax += taxable_in_band * band["rate"]
        remaining -= taxable_in_band

    tax_before_relief = round_money(raw_tax)
    personal_relief = round_money(active_rules["personal_relief"])
    paye = max(ZERO, round_money(tax_before_relief - personal_relief))

    return {
        "gross_salary": gross,
        "nssf": nssf,
        "shif": shif,
        "housing_levy": housing_levy,
        "taxable_pay": taxable_pay,
        "tax_before_relief": tax_before_relief,
        "personal_relief": personal_relief,
        "paye": paye,
    }


def format_breakdown(breakdown: dict[str, Decimal]) -> dict[str, str]:
    return {key: f"{value:.2f}" for key, value in breakdown.items()}
