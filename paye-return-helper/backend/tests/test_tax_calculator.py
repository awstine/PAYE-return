from decimal import Decimal
import pytest

from tax_calculator import calculate_paye, load_tax_rules, round_money


@pytest.mark.parametrize(
    ("gross", "nssf", "shif", "housing_levy", "taxable_pay", "tax_before_relief", "paye"),
    [
        ("20000.00", "1200.00", "550.00", "300.00", "17950.00", "1795.00", "0.00"),
        ("30000.00", "1800.00", "825.00", "450.00", "26925.00", "3131.25", "731.25"),
        ("85000.00", "4320.00", "2337.50", "1275.00", "77067.50", "17903.60", "15503.60"),
        ("1000000.00", "4320.00", "27500.00", "15000.00", "953180.00", "295896.35", "293496.35"),
    ],
)
def test_golden_examples_match_to_the_cent(
    gross, nssf, shif, housing_levy, taxable_pay, tax_before_relief, paye
):
    result = calculate_paye(gross)

    assert result["gross_salary"] == Decimal(gross)
    assert result["nssf"] == Decimal(nssf)
    assert result["shif"] == Decimal(shif)
    assert result["housing_levy"] == Decimal(housing_levy)
    assert result["taxable_pay"] == Decimal(taxable_pay)
    assert result["tax_before_relief"] == Decimal(tax_before_relief)
    assert result["personal_relief"] == Decimal("2400.00")
    assert result["paye"] == Decimal(paye)


def test_zero_and_low_gross_clamp_taxable_pay_and_apply_shif_minimum():
    zero_result = calculate_paye("0")
    assert zero_result["nssf"] == Decimal("0.00")
    assert zero_result["shif"] == Decimal("300.00")
    assert zero_result["housing_levy"] == Decimal("0.00")
    assert zero_result["taxable_pay"] == Decimal("0.00")
    assert zero_result["tax_before_relief"] == Decimal("0.00")
    assert zero_result["paye"] == Decimal("0.00")

    low_result = calculate_paye("5000")
    assert low_result["nssf"] == Decimal("300.00")
    assert low_result["shif"] == Decimal("300.00")
    assert low_result["housing_levy"] == Decimal("75.00")
    assert low_result["taxable_pay"] == Decimal("4325.00")
    assert low_result["paye"] == Decimal("0.00")


def test_nssf_cap_boundary():
    at_cap = calculate_paye("72000.00")
    above_cap = calculate_paye("72000.01")

    assert at_cap["nssf"] == Decimal("4320.00")
    assert above_cap["nssf"] == Decimal("4320.00")


@pytest.mark.parametrize(
    ("target_taxable", "expected_tax_before_relief", "expected_paye"),
    [
        # Exact band 1 ceiling: 24,000 * 10% = 2,400.00 (PAYE = 0.00 after 2,400 relief)
        (Decimal("24000.00"), Decimal("2400.00"), Decimal("0.00")),
        # Exact band 2 ceiling: 24,000 + 8,333 = 32,333 -> 2,400 + 2,083.25 = 4,483.25
        (Decimal("32333.00"), Decimal("4483.25"), Decimal("2083.25")),
        # Exact band 3 ceiling: 500,000 -> 4,483.25 + 140,300.10 = 144,783.35
        (Decimal("500000.00"), Decimal("144783.35"), Decimal("142383.35")),
        # Exact band 4 ceiling: 800,000 -> 144,783.35 + 97,500.00 = 242,283.35
        (Decimal("800000.00"), Decimal("242283.35"), Decimal("239883.35")),
        # Just above band 4 ceiling: 800,001 -> +0.35
        (Decimal("800001.00"), Decimal("242283.70"), Decimal("239883.70")),
    ],
)
def test_exact_tax_band_boundaries(target_taxable, expected_tax_before_relief, expected_paye):
    # Use zero deductions to hit exact taxable pay boundaries directly.
    rules = load_tax_rules()
    rules["nssf_rate"] = Decimal("0")
    rules["shif_rate"] = Decimal("0")
    rules["shif_min"] = Decimal("0")
    rules["housing_levy_rate"] = Decimal("0")

    result = calculate_paye(target_taxable, rules=rules)

    assert result["taxable_pay"] == target_taxable
    assert result["tax_before_relief"] == expected_tax_before_relief
    assert result["paye"] == expected_paye


@pytest.mark.parametrize(
    ("gross", "expected_taxable", "expected_tax_before_relief", "expected_paye"),
    [
        ("26740.95", "24000.00", "2400.00", "0.00"),
        ("36025.62", "32333.00", "4483.25", "2083.25"),
        ("526704.96", "500000.00", "144783.35", "142383.35"),
        ("840020.88", "800000.00", "242283.35", "239883.35"),
    ],
)
def test_default_rules_hit_exact_band_boundaries(
    gross, expected_taxable, expected_tax_before_relief, expected_paye
):
    result = calculate_paye(gross)

    assert result["taxable_pay"] == Decimal(expected_taxable)
    assert result["tax_before_relief"] == Decimal(expected_tax_before_relief)
    assert result["paye"] == Decimal(expected_paye)


def test_rounding_is_half_up_not_bankers_rounding():
    assert round_money(Decimal("0.005")) == Decimal("0.01")
    assert round_money(Decimal("0.025")) == Decimal("0.03")
    assert round_money(Decimal("12.345")) == Decimal("12.35")

    # 100.33 * 1.5% = 1.50495 -> 1.50; 100.34 * 1.5% = 1.5051 -> 1.51
    # 101 * 1.5% = 1.515 -> 1.52 (half up), 103 * 1.5% = 1.545 -> 1.55 (half up)
    assert calculate_paye("101")["housing_levy"] == Decimal("1.52")
    assert calculate_paye("103")["housing_levy"] == Decimal("1.55")


def test_negative_or_invalid_gross_salary_raises_value_error():
    with pytest.raises(ValueError):
        calculate_paye("-1")
    with pytest.raises(ValueError):
        calculate_paye("abc")
    with pytest.raises(ValueError):
        calculate_paye("NaN")
