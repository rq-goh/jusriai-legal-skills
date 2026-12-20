# Calculation Rules

Derivation rules for the shared matter model. Every calculation is stated in prose and formula only — **no
executable code**.

**Governed by** [`docs/approved-migration-rules.md`](../../../docs/approved-migration-rules.md); field names are
those of [`knowledge/shared/schemas/matter-schema.md`](../schemas/matter-schema.md). Where the approved rules do
not define a calculation, the legacy behaviour is preserved rather than replaced. `f010v2` and `f050a` are out of
scope. Nothing under `legacy/` is modified.

---

## Conventions applying to every calculation

**Missing required input.** A calculation does not run on partial data. If a required input is unanswered the
output stays unset, the calculation is reported as blocked, and the missing field is named. No value is invented,
inferred or defaulted into a required input. This is the operating discipline carried over from the legacy skill
and it overrides any convenience default.

**`ZERO()` semantics.** In the completion-account sums the legacy scripts wrap every term in `ZERO(…)`, meaning
"treat unanswered as zero". That is preserved **only** for the account line items listed in CALC-016 to CALC-022:
an inapplicable line contributes zero rather than blocking the statement. It does **not** apply to the option,
deposit or completion calculations, where a missing input blocks.

**Gated lines.** Where a line is gated off (not tenanted, no MCST, not commercial, no agent), its amount is zero.
Legacy achieves this with `«SET … TO 0»` in the document body; here it is a rule-layer value, because the
template-side assignment is not migrated.

**Rounding (TA-3).** Intermediate arithmetic runs at full decimal precision. Rounding happens once, where a value
becomes a money field: 2 decimal places, half-up. Statement totals are computed from the **rounded** line items
so a printed account adds up as displayed. Apportionment multipliers are never rounded — they are held as exact
integer numerator/denominator pairs.

**Override.** "No" means the value is derived and read-only, matching the legacy `GRAY`. Where a calculation is
marked dual-mode, the user supplies one side of a pair and the other is derived; that is an input choice, not an
override of a computed figure.

**Dates.** All date arithmetic is on calendar dates. `+ n days` and `+ n months − 1 day` follow the civil
calendar, so leap years need no special case. Legacy `DAYS FROM(a, b)` means `b − a`.

**Worked examples** use clean numbers and are illustrative, not fixtures derived from the lawyer's response. Per
`AMR-003`, arithmetic slips in that response are typos and the stated rules govern.

---

## 1. Option period and expiry

### CALC-001 — Option expiry date from option date + option period

| | |
|---|---|
| **Name** | Option expiry date from period |
| **Applies to** | F010, F011, `info` |
| **Required inputs** | `option.date`, `option.period_days` |
| **Output** | `option.expiry_date` |
| **Formula** | `option.expiry_date = option.date + option.period_days days` |
| **Preconditions** | `option.period_input_side = period` |
| **Missing input** | Blocks. Neither input has a default. |
| **Rounding** | n/a |
| **Override** | No — derived and read-only whenever the period is the entered side |
| **Legacy** | `OPTIONPERIOD` (F010, F011, `info`), forward branch `SET OptionExpiryDate TO (OptionDate + OptionPeriod DAYS)` |
| **Rule** | AMR-004 |
| **Example** | `option.date` 2026-08-01, `option.period_days` 14 → `option.expiry_date` **2026-08-15** |

Exclusive day count: the option date itself is not counted as a day of the period. F010's legacy `+1` on the
reverse branch is not migrated (CALC-002).

### CALC-002 — Option period from option date + expiry date

| | |
|---|---|
| **Name** | Option period from expiry date |
| **Applies to** | F010, F011, `info` |
| **Required inputs** | `option.date`, `option.expiry_date` |
| **Output** | `option.period_days` |
| **Formula** | `option.period_days = option.expiry_date − option.date` (in days) |
| **Preconditions** | `option.period_input_side = expiry_date`; `option.expiry_date ≥ option.date` |
| **Missing input** | Blocks |
| **Rounding** | Whole days; the subtraction is always integral |
| **Override** | No |
| **Legacy** | `OPTIONPERIOD` reverse branch. F011 and `info`: `DAYS FROM (OptionDate, OptionExpiryDate)` — adopted. F010: the same expression **`+1`** — **not migrated** (AMR-004) |
| **Rule** | AMR-004 |
| **Example** | `option.date` 2026-08-01, `option.expiry_date` 2026-08-31 → `option.period_days` **30** |

CALC-001 and CALC-002 are exact inverses, so the pair round-trips losslessly: 2026-08-01 + 14 days →
2026-08-15, and 2026-08-15 − 2026-08-01 → 14. Under F010's legacy `+1` the round trip returned 15, which is why
it is dropped.

---

## 2. Completion date and period

### CALC-003 — Completion date from exercise date + completion period

| | |
|---|---|
| **Name** | Scheduled completion date from period |
| **Applies to** | F010, F011, `info`; consumed by F050, F055, F060 |
| **Required inputs** | `option.exercise_date`, `completion.period_weeks` |
| **Output** | `completion.scheduled_date` |
| **Formula** | `completion.scheduled_date = option.exercise_date + (completion.period_weeks × 7) days` |
| **Preconditions** | `completion.period_input_side = period`. The anchor is the **exercise** date, never `option.expiry_date` |
| **Missing input** | Blocks. In particular the completion date cannot be derived before the option has been exercised |
| **Rounding** | n/a — whole weeks in, whole days out |
| **Override** | No when the period is the entered side; the date is directly entered on the other path (CALC-004) |
| **Legacy** | `COMPLETIONPERIOD` forward branch, `SET CompletionDateScheduled TO (OptionExerciseDate + (CompletionPeriod * 7) DAYS)`. F010's `Completion Period Details` dialog anchors on `OptionExpiryDateTemp` — **not migrated** |
| **Rule** | AMR-005 |
| **Example** | `option.exercise_date` 2026-08-20, `completion.period_weeks` 8 → 56 days → `completion.scheduled_date` **2026-10-15** |

### CALC-004 — Internal elapsed duration when the completion date is supplied

| | |
|---|---|
| **Name** | Elapsed completion duration |
| **Applies to** | F010, F011, `info` (internal only) |
| **Required inputs** | `option.exercise_date`, `completion.scheduled_date` |
| **Output** | `completion.elapsed_days` |
| **Formula** | `completion.elapsed_days = completion.scheduled_date − option.exercise_date` (in days) |
| **Preconditions** | `completion.period_input_side = date`; `completion.scheduled_date ≥ option.exercise_date` |
| **Missing input** | Blocks |
| **Rounding** | Whole days. **Not** divided by 7 and **never** written to `completion.period_weeks` |
| **Override** | No |
| **Legacy** | `COMPLETIONPERIOD` reverse branch, `SET CompletionPeriod TO ((DAYS FROM (CompletionDateScheduled, OptionExerciseDate))/7)`. Two legacy defects are **not migrated**: the arguments are reversed (yielding a negative), and the result is written into a weeks-denominated field. `info.cmp` omits the `/7` entirely |
| **Rule** | AMR-005, TA-4 |
| **Example** | `option.exercise_date` 2026-08-20, `completion.scheduled_date` 2026-10-25 → `completion.elapsed_days` **66** |

`completion.period_weeks` is left unset on this path. 66 days is not a whole number of weeks, and no weeks
figure is derived or rendered — F010/F011 print the fixed date in that case.

---

## 3. Deposit

### CALC-005 — Deposit amount from purchase price × deposit percentage

| | |
|---|---|
| **Name** | Deposit total from percentage |
| **Applies to** | F010, F011, `info`; consumed by F050, F055 |
| **Required inputs** | `sale.price_amount`, `deposit.percentage` |
| **Output** | `deposit.total_amount` |
| **Formula** | `deposit.total_amount = sale.price_amount × deposit.percentage / 100` |
| **Preconditions** | `deposit.input_side = percentage` |
| **Missing input** | Blocks |
| **Rounding** | Money boundary — 2 dp half-up |
| **Override** | No when the percentage is the entered side |
| **Legacy** | `OPTIONEXERCISEAMT` forward branch, in which `((PropPrice * OptionPercentage) / 100)` is the gross deposit before the option fee is deducted. Legacy stores no gross-deposit field |
| **Rule** | AMR-006 |
| **Example** | `sale.price_amount` 500,000.00, `deposit.percentage` 5.00 → `deposit.total_amount` **25,000.00** |

### CALC-006 — Amount payable on exercise = deposit − option fee

| | |
|---|---|
| **Name** | Amount payable on exercise |
| **Applies to** | F010, F011, `info`; consumed by F050, F055 |
| **Required inputs** | `deposit.total_amount`, `option.fee_amount` |
| **Output** | `deposit.amount_payable_on_exercise` |
| **Formula** | `deposit.amount_payable_on_exercise = deposit.total_amount − option.fee_amount` |
| **Preconditions** | `deposit.total_amount ≥ option.fee_amount`, so the result is never negative |
| **Missing input** | Blocks. `option.fee_amount` is required, not defaulted to zero — a nil option fee must be entered as 0 |
| **Rounding** | Money boundary — 2 dp half-up |
| **Override** | No |
| **Legacy** | `OPTIONEXERCISEAMT`, `SET OptionExerciseAmt TO (((PropPrice * OptionPercentage) / 100) - OptionAmt)`. The `Sale Price Details` dialog omits the `- OptionAmt` subtraction — **not migrated** (AMR-006) |
| **Rule** | AMR-006 |
| **Example** | `deposit.total_amount` 25,000.00, `option.fee_amount` 1,000.00 → **24,000.00** |

Applies identically on both input paths. Where the deposit is entered as an amount: 100,000.00 − 1,000.00 =
**99,000.00**.

### CALC-007 — Total deposit representation, and percentage from amount

| | |
|---|---|
| **Name** | Total deposit representation |
| **Applies to** | F050, F055 (statement line); F010, F011 (contractual deposit) |
| **Required inputs** | `option.fee_amount`, `deposit.amount_payable_on_exercise` |
| **Output** | `deposit.total_amount`; on the amount path also `deposit.percentage` |
| **Formula** | `deposit.total_amount = option.fee_amount + deposit.amount_payable_on_exercise`. Reverse percentage: `deposit.percentage = deposit.total_amount × 100 / sale.price_amount` |
| **Preconditions** | For the percentage, `sale.price_amount > 0` |
| **Missing input** | Account line: `ZERO()` semantics — an unanswered component contributes zero. Contract side: blocks |
| **Rounding** | Money 2 dp half-up; percentage 2 dp half-up |
| **Override** | No |
| **Legacy** | `PROPDEPOSIT` = `ZERO(OptionAmt) + ZERO(OptionExerciseAmt)` (F050, F055). Reverse percentage from `OPTIONEXERCISEAMT`: `SET OptionPercentage TO ((OptionExerciseAmt + OptionAmt) * 100 / PropPrice)` |
| **Rule** | AMR-006, AMR-007 |
| **Example** | `option.fee_amount` 1,000.00 + `deposit.amount_payable_on_exercise` 24,000.00 → `deposit.total_amount` **25,000.00**; percentage = 25,000 × 100 / 500,000 = **5.00%** |

**Invariant.** CALC-005 → CALC-006 → CALC-007 must close:
`deposit.total_amount = option.fee_amount + deposit.amount_payable_on_exercise`. Assert it on both input paths.
The completion accounts' single "Deposit" line is this same figure — the two-component wording is presentational
(`AMR-007`).

**`deposit.total_amount` means the contractual deposit** (`TA-7`). It may be entered directly or derived from
`sale.price_amount × deposit.percentage`; both paths yield the same field. There is **no** separate
"amount actually received" concept, and none is to be introduced: the completion accounts use the contractual
deposit. If the client later distinguishes a received amount, that is a new field and a new rule, not a
reinterpretation of this one.

---

## 4. GST

### CALC-008 — GST amount

| | |
|---|---|
| **Name** | GST on the purchase price |
| **Applies to** | F050, F055 |
| **Required inputs** | `property.use_type`, `sale.price_amount`, `gst.rate_percent` |
| **Output** | `gst.applicable`, `gst.base_amount`, `gst.amount` |
| **Formula** | `gst.applicable = (property.use_type = commercial)`. If false: `gst.amount = 0`. If true: `gst.base_amount = sale.price_amount`; `gst.amount = gst.base_amount × gst.rate_percent / 100` |
| **Preconditions** | `gst.rate_percent` is required when and only when `gst.applicable` is true |
| **Missing input** | If applicable and the rate is unanswered, blocks. **No default rate** — F050's `DEFAULT GSTRate TO "7"` is not migrated, because an unattended interview must not silently produce a rate |
| **Rounding** | Money boundary — 2 dp half-up |
| **Override** | No for `gst.applicable` and `gst.amount`; the rate is an input |
| **Legacy** | `GSTCalculate` (F050): `IF GSTRate = "7" SET GST TO (PropPrice * 0.07)`, `IF GSTRate = "9" SET GST TO (PropPrice * 0.09)`, `GRAY GST`. F055's 3/4/5 `ELSE IF` ladder is **not migrated** |
| **Rule** | AMR-013, TA-2 |
| **Example** | Commercial, `sale.price_amount` 500,000.00, `gst.rate_percent` 9.00 → `gst.amount` **45,000.00**. Residential → `gst.amount` **0.00**, no rate collected |

The existing client workflow is retained: commercial attracts GST on the purchase price, residential attracts
none. No vendor-registration or time-of-supply test is performed. F010's staged GST wording drives no arithmetic.

---

## 5. Apportionment foundations

These four calculations feed the three apportioned lines (CALC-013 to CALC-015). One shared boundary date and one
shared decomposition serve both accounts, so F050 and F055 reconcile by construction.

### CALC-009 — Apportionment start date `[A]`

| | |
|---|---|
| **Name** | Apportionment start date |
| **Applies to** | F050, F055 — every apportioned line |
| **Required inputs** | `completion.scheduled_date` |
| **Output** | `apportionments.start_date` |
| **Formula** | `apportionments.start_date = completion.scheduled_date + 1 day` |
| **Preconditions** | None beyond a known completion date |
| **Missing input** | Blocks — no apportionment can be computed without a completion date |
| **Rounding** | n/a |
| **Override** | No |
| **Legacy** | F050 renders `«CompletionDateScheduled + 1 DAYS»`. F055 renders `«CompletionDateScheduled»` with no `+ 1 DAYS` — **corrected** to match F050 so the two accounts tie |
| **Rule** | AMR-009 |
| **Example** | `completion.scheduled_date` 2026-08-20 → `apportionments.start_date` **2026-08-21** |

The vendor bears the completion date itself; the purchaser's share starts the following day. One value feeds
rent, property tax, maintenance and any further outgoing, in both accounts.

### CALC-010 — Billing period end date `[B]`

| | |
|---|---|
| **Name** | Billing period end date |
| **Applies to** | F050, F055 — per apportioned line |
| **Required inputs** | the line's period start date and billing period — `property.tax_period_start_date` + `property.tax_billing_period`; `tenancy.rent_period_start_date` + `tenancy.rent_billing_period`; `mcst.maintenance_period_start_date` + `mcst.maintenance_billing_period` |
| **Output** | `apportionments.<line>.end_date` — `property_tax`, `rent`, `maintenance` |
| **Formula** | `end_date = period_start_date + months_in_period months − 1 day`, where `months_in_period` = 1 (monthly), 3 (quarterly), 6 (half-yearly), 12 (annual) |
| **Preconditions** | Both inputs answered for the line being produced |
| **Missing input** | Blocks that line only; other lines still compute |
| **Rounding** | n/a |
| **Override** | No — read-only, matching the legacy `GRAY` |
| **Legacy** | `PropTaxCalculate`, `RentPeriodCalculate`, `MaintenanceAmtCalculate`: `SET …EndDate TO …StartDate + {1,3,6,12} MONTHS - 1 DAYS`. Period codes `ONE`/`TWO`/`THREE`/`FOUR` |
| **Rule** | AMR-011 |
| **Example** | Quarterly, start 2026-07-01 → 2026-07-01 + 3 months − 1 day → `end_date` **2026-09-30** |

### CALC-011 — Monthly amount per apportioned line

| | |
|---|---|
| **Name** | Monthly amount |
| **Applies to** | F050, F055 — per apportioned line |
| **Required inputs** | Rent: `tenancy.rent_amount`, `tenancy.rent_billing_period`. Maintenance: `mcst.maintenance_fee_amount`, `mcst.maintenance_billing_period`. Property tax: `property.annual_value`, `property.tax_rate_percent` |
| **Output** | `tenancy.monthly_rent_amount`, `mcst.monthly_maintenance_amount`, `apportionments.property_tax.monthly_amount` |
| **Formula** | Rent and maintenance: `monthly = period_charge / months_in_period`. Property tax: `annual_tax = property.annual_value × property.tax_rate_percent / 100`; `monthly = annual_tax / 12` |
| **Preconditions** | The entered charge is the charge for **one billing period**, not a monthly figure — legacy prompts read "Rent Per Period" and "Maintenance Fee Per Period" |
| **Missing input** | Blocks that line only |
| **Rounding** | Held at full precision for use by CALC-012; rounded to 2 dp half-up only where printed |
| **Override** | No |
| **Legacy** | `SET MonthlyRent TO Rent / {1,3,6,12}`; `SET MonthlyMaintenance TO MaintenanceFee / {1,3,6,12}`; `SET PropTax TO (PropTaxAV * PropTaxRate / 100 * {1/12,1/4,1/2,1})` then `SET PropTaxMonthly TO (PropTax / {1,3,6,12})` |
| **Rule** | AMR-011 |
| **Example** | Rent 9,000.00 quarterly → monthly **3,000.00**. AV 30,000.00 at 10.00% → annual 3,000.00 → monthly **250.00** |

**Property tax consistency.** The legacy two-step scales the annual charge to the billing period and then divides
by the same number of months, so it reduces to `annual ÷ 12` for every period code. The single-step formula above
is therefore identical to legacy, not a simplification of it. `property.tax_billing_period` affects only
CALC-010.

### CALC-012 — Apportionment period decomposition

| | |
|---|---|
| **Name** | Month and fraction decomposition |
| **Applies to** | F050, F055 — every apportioned line |
| **Required inputs** | `apportionments.start_date` `[A]`, the line's `end_date` `[B]` |
| **Output** | per line: `whole_months` (X), `first_partial_numerator` / `first_partial_denominator` (Y), `final_partial_numerator` / `final_partial_denominator` (Z) |
| **Preconditions** | `[B] ≥ [A]`. If `[B] < [A]` the inputs are **invalid**: block the calculation and request correction of the period start date. Never emit a negative apportionment, never silently substitute zero, never silently roll the billing period forward (`TA-9`) |
| **Missing input** | Blocks that line only. A failed `[B] ≥ [A]` check is an input error, not a missing input, and is reported as such |
| **Rounding** | **None.** X is an integer; Y and Z are exact integer numerator/denominator pairs and are never reduced to a rounded decimal |
| **Override** | No |
| **Legacy** | Replaces `SET …Apportion TO (charge − (charge × …ApportionPeriod / (DAYS FROM(start, end) + 1)))` and the `…ApportionPeriodMonth` / `…ApportionPeriodDays` / `…TempDate` breakdown entirely. The legacy elapsed-share formula is a different quantity and is not migrated |
| **Rule** | AMR-010, TA-3, TA-5 |

Let `A2` = days in the month of `[A]`, `B2` = days in the month of `[B]`, `A1 = A2 − dd[A] + 1`, `B1 = dd[B]`,
and `M = 12 × (yyyy[B] − yyyy[A]) + MM[B] − MM[A]`. `firstA` is true when `dd[A]` is the 1st; `lastB` is true
when `dd[B]` is the last day of its month.

| Case | X | Y | Z |
|---|---|---|---|
| same month and year, and **not** (`firstA` and `lastB`) | 0 | `(dd[B] − dd[A] + 1) / A2` | 0 |
| `firstA` and `lastB` | `M + 1` | 0 | 0 |
| not `firstA`, and `lastB` | `M` | `A1 / A2` | 0 |
| `firstA`, and not `lastB` | `M` | 0 | `B1 / B2` |
| not `firstA`, and not `lastB` | `M − 1` | `A1 / A2` | `B1 / B2` |

Evaluate the same-month row **first**; it is the one case the general four-way branch does not cover.

**Examples**

| `[A]` | `[B]` | X | Y | Z | Reads as |
|---|---|---|---|---|---|
| 2026-08-18 | 2026-08-29 | 0 | 12/31 | 0 | 12/31 days |
| 2026-08-18 | 2026-08-31 | 0 | 14/31 | 0 | 14/31 days |
| 2026-08-01 | 2026-08-31 | 1 | 0 | 0 | 1 month |
| 2026-08-18 | 2026-09-29 | 0 | 14/31 | 29/30 | 14/31 + 29/30 days |
| 2026-08-18 | 2026-09-30 | 1 | 14/31 | 0 | 1 month 14/31 days |
| 2026-08-01 | 2026-09-30 | 2 | 0 | 0 | 2 months |
| 2026-08-18 | 2027-03-29 | 6 | 14/31 | 29/31 | 6 months 14/31 + 29/31 days |
| 2026-08-18 | 2027-03-31 | 7 | 14/31 | 0 | 7 months 14/31 days |

**Multi-year spans.** The approved table tabulates a single year rollover as `MM[B] + 12 − MM[A]`. `M` above
generalises that to `12 × (yyyy[B] − yyyy[A]) + MM[B] − MM[A]`, which reproduces every tabulated row. Stated as
an assumption (`AMR-010`), not as new logic.

---

## 6. The three apportioned lines

All three apply the same formula: `amount = monthly_amount × (X + Y + Z)`, with X, Y, Z from CALC-012. They
differ only in their source charge, their gate and their sign in the statement.

### CALC-013 — Rent apportionment

| | |
|---|---|
| **Name** | Rent apportionment |
| **Applies to** | F050, F055 |
| **Required inputs** | `tenancy.monthly_rent_amount` (CALC-011), `apportionments.rent.whole_months` / partial pairs (CALC-012) |
| **Output** | `apportionments.rent.amount` |
| **Formula** | `amount = tenancy.monthly_rent_amount × (X + Y + Z)` |
| **Preconditions** | `property.occupancy = tenanted` |
| **Missing input** | Gate false → **0.00**, and the line is not produced. Gate true with a missing input → blocks. An invalid period (`[B] < [A]`) blocks with a correction request, per CALC-012 (`TA-9`) |
| **Rounding** | 2 dp half-up, applied once to the line total |
| **Override** | No |
| **Legacy** | `RentPeriodCalculate` → `RentApportion`; `«SET RentApportion TO 0»` in the not-tenanted branch, now a rule-layer zero |
| **Rule** | AMR-010, AMR-012 |
| **Example** | Monthly rent 3,000.00; `[A]` 2026-08-21, `[B]` 2026-08-31 → X=0, Y=11/31, Z=0 → 3,000 × 11/31 = 1,064.516… → **1,064.52** |

**Sign.** Rent apportionment is a **credit to the purchaser** — deducted in both accounts (`LESS` in F050 and in
F055's `CalculateCompTemp1`). It is the one apportioned line that is not an addition, and that must not be
unified with the other two.

### CALC-014 — Property tax apportionment

| | |
|---|---|
| **Name** | Property tax apportionment |
| **Applies to** | F050, F055 |
| **Required inputs** | `apportionments.property_tax.monthly_amount` (CALC-011), decomposition (CALC-012) |
| **Output** | `apportionments.property_tax.amount` |
| **Formula** | `amount = apportionments.property_tax.monthly_amount × (X + Y + Z)` |
| **Preconditions** | None — always produced in both accounts |
| **Missing input** | Blocks, including on an invalid period (`[B] < [A]`), per CALC-012 (`TA-9`). Property tax is not a gated line, so `property.annual_value`, `property.tax_rate_percent`, `property.tax_billing_period` and `property.tax_period_start_date` are all required |
| **Rounding** | 2 dp half-up, once |
| **Override** | No |
| **Legacy** | `PropTaxCalculate` → `PropTaxApportion` |
| **Rule** | AMR-010, AMR-011 |
| **Example** | AV 30,000.00 at 10.00% → monthly 250.00. Annual billing from 2026-01-01 → `[B]` 2026-12-31; `[A]` 2026-08-21 → X=4, Y=11/31, Z=0 → 250 × (4 + 11/31) = 1,088.709… → **1,088.71** |

**Sign.** Addition (`ADD`) in both accounts.

### CALC-015 — Maintenance / MCST apportionment

| | |
|---|---|
| **Name** | Maintenance and sinking-fund apportionment |
| **Applies to** | F050, F055 |
| **Required inputs** | `mcst.monthly_maintenance_amount` (CALC-011), decomposition (CALC-012) |
| **Output** | `apportionments.maintenance.amount` |
| **Formula** | `amount = mcst.monthly_maintenance_amount × (X + Y + Z)` |
| **Preconditions** | `mcst.subject_to_mcst` is true |
| **Missing input** | Gate false → **0.00**, line not produced. Gate true with a missing input → blocks. An invalid period (`[B] < [A]`) blocks with a correction request, per CALC-012 (`TA-9`) |
| **Rounding** | 2 dp half-up, once |
| **Override** | No |
| **Legacy** | `MaintenanceAmtCalculate` → `MaintenanceApportion`; `«SET MaintenanceApportion TO 0»` in the else branch, now a rule-layer zero. The gate was `PropFlatType = "Flat"`; it is now the explicit MCST answer (`AMR-020`) |
| **Rule** | AMR-010, AMR-011, AMR-020 |
| **Example** | Fee 900.00 quarterly → monthly 300.00. Quarter from 2026-07-01 → `[B]` 2026-09-30; `[A]` 2026-08-21 → X=1, Y=11/31, Z=0 → 300 × (1 + 11/31) = 406.451… → **406.45** |

**Sign.** Addition (`ADD`) in both accounts.

---

## 7. Externally supplied totals

### CALC-016 — CPF refund total

| | |
|---|---|
| **Name** | Total CPF refund |
| **Applies to** | F055; `info` |
| **Required inputs** | `cpf_refunds[].amount` for every entry |
| **Output** | `cpf_refunds.total_amount` |
| **Formula** | `cpf_refunds.total_amount = sum(cpf_refunds[].amount)` |
| **Preconditions** | `redemption.types` contains `cpf`. Empty list → 0.00 |
| **Missing input** | An unanswered entry amount counts as **zero** (`ZERO()` semantics), matching the legacy accumulator, which adds an unanswered `CPFIndividualRefund` without failing |
| **Rounding** | Inputs are already 2 dp; the sum is exact |
| **Override** | No on the total. The per-vendor amounts are **inputs** |
| **Legacy** | `info.docx` body accumulator: `«SET CPFRefund TO 0»` before the vendor repeat, then `«SET CPFRefund TO (CPFRefund + CPFIndividualRefund)»` inside it. Moves into the rule layer as a sum over `cpf_refunds[]` |
| **Rule** | AMR-014, AMR-015 |
| **Example** | Two vendors, 50,000.00 and 30,000.00 → `cpf_refunds.total_amount` **80,000.00** |

**No calculation of the underlying figure.** CPF accrued interest is never computed. Each amount is entered from
the CPF Board's statement.

### CALC-017 — Loan redemption total

| | |
|---|---|
| **Name** | Total loan redemption |
| **Applies to** | F055; `info` |
| **Required inputs** | `loan_redemptions[].amount` for every entry |
| **Output** | `loan_redemptions.total_amount` |
| **Formula** | `loan_redemptions.total_amount = sum(loan_redemptions[].amount)` |
| **Preconditions** | `redemption.types` contains `loan`. Empty list → 0.00 |
| **Missing input** | An unanswered entry amount counts as **zero**, matching legacy, which explicitly defaults both amounts before summing |
| **Rounding** | Inputs are already 2 dp; the sum is exact |
| **Override** | No on the total. The per-facility amounts are **inputs** |
| **Legacy** | `REDEMPTIONTOTALAMT`: `IF !ANSWERED(RedemptionOverdraftAmt) SET RedemptionOverdraftAmt TO 0 END IF`, same for the housing loan, then `RedemptionOverdraftAmt + RedemptionHousingLoanAmt`. Summing both amounts is why the facility type is effectively multi-valued |
| **Rule** | AMR-014, AMR-015 |
| **Example** | Housing loan 180,000.00 + overdraft 20,000.00 → `loan_redemptions.total_amount` **200,000.00** |

**No estimation.** Redemption figures come from the lender's redemption statement.

**CPF and loan are not alternatives.** Both totals may be non-zero in the same matter and both are deducted
(CALC-019). The legacy arithmetic already did this unconditionally; only the display conditions were exclusive.

### CALC-018 — Agent commission: no derivation

| | |
|---|---|
| **Name** | Housing agent's commission |
| **Applies to** | F010, F011 (clause, uses the rate); F055 (deduction, uses the amount) |
| **Required inputs** | none — both fields are independent inputs |
| **Output** | none derived. `agent.commission_rate_percent` and `agent.commission_amount` are each user-entered |
| **Formula** | **No calculation is performed.** `agent.commission_amount` is never derived from `agent.commission_rate_percent`, and the rate is never derived from the amount. Neither field overwrites the other when both are present |
| **Preconditions** | `agent.name` gates the F010/F011 clause; the **presence** of `agent.commission_amount` gates the F055 deduction line, independently of the rate and of the name |
| **Missing input** | `agent.commission_amount` absent → the F055 line is not produced and contributes **0.00**. Absent and zero are not equivalent. A rate without an amount yields a clause but no deduction, which is the legacy behaviour |
| **Rounding** | n/a — no arithmetic. The entered amount is stored as given, 2 dp |
| **Override** | n/a — both are inputs. For F055 the entered `agent.commission_amount` is **authoritative** and is never recomputed or replaced |
| **Legacy** | The `Property Agent Details` dialog in F010/F011 contains `SET AgentCommission TO (AgentCommissionRate)/100 * (PropPrice)`, but it is a **dialog script, not a `<hd:computation>`**, and neither option document body prints `AgentCommission` — both print `«AgentCommissionRate»` only. `f055.cmp` defines `AgentCommission` as a plain input and no rate field at all, so there is nothing to derive it from in the document that uses it |
| **Rule** | AMR-016, TA-8 |
| **Example** | Rate 2.00% entered → F010 clause states 2%. Commission amount 10,000.00 entered → F055 deducts 10,000.00. If both are present, both stand as entered; no reconciliation is attempted |

---

## 8. Completion-account totals

### CALC-019 — Vendor combined deductions and subtotal

| | |
|---|---|
| **Name** | Vendor proceeds before apportionments |
| **Applies to** | F055 |
| **Required inputs** | `sale.price_amount`, `gst.amount`, `deposit.total_amount`, `cpf_refunds.total_amount`, `loan_redemptions.total_amount`, `tenancy.security_deposit_amount`, `agent.commission_amount`, `apportionments.rent.amount`, `completion.vendor_solicitor_bills_amount` |
| **Output** | `completion_account.vendor.proceeds_before_apportionments` |
| **Formula** | `= sale.price_amount + gst.amount − deposit.total_amount − cpf_refunds.total_amount − loan_redemptions.total_amount − tenancy.security_deposit_amount − agent.commission_amount − apportionments.rent.amount − completion.vendor_solicitor_bills_amount` |
| **Preconditions** | None — every deducted term may legitimately be zero |
| **Missing input** | `ZERO()` semantics throughout: an unanswered or inapplicable term contributes 0.00 |
| **Rounding** | Terms are already rounded line items; the subtotal is their exact sum |
| **Override** | No |
| **Legacy** | `CalculateCompTemp1` = `ZERO(PropPrice) + ZERO(GST) − ZERO(PROPDEPOSIT) − ZERO(CPFRefund) − ZERO(REDEMPTIONTOTALAMT) − ZERO(TenantDeposit) − ZERO(AgentCommission) − ZERO(RentApportion) − ZERO(VenSolBills)` |
| **Rule** | AMR-017 |
| **Example** | 500,000.00 + 0.00 − 25,000.00 − 80,000.00 − 200,000.00 − 0.00 − 10,000.00 − 0.00 − 3,000.00 = **182,000.00** |

GST is **added** to what the vendor receives, matching the live legacy total. The dead `SalesLessRentEtc`, which
omits GST, is not migrated.

### CALC-020 — Stakeholder money add-back

| | |
|---|---|
| **Name** | Release of option monies held in stakeholding |
| **Applies to** | F055 |
| **Required inputs** | `stakeholder_monies.held_by_vendor_solicitors`, `deposit.amount_payable_on_exercise` |
| **Output** | `stakeholder_monies.release_amount` |
| **Formula** | If `held_by_vendor_solicitors` is true: `release_amount = deposit.amount_payable_on_exercise`. Otherwise `0.00` |
| **Preconditions** | None |
| **Missing input** | Flag unanswered → blocks; it is a required election in both Option documents and F055 |
| **Rounding** | Copies an already-rounded figure |
| **Override** | No |
| **Legacy** | F055 body reuses `«OptionExerciseAmt»` for this line and zeroes that same field in the else branch (`«SET OptionExerciseAmt TO 0»`) |
| **Rule** | AMR-008 |
| **Example** | Stakeholding yes, `deposit.amount_payable_on_exercise` 24,000.00 → `release_amount` **24,000.00** |

**Not double counting.** The stakeheld sum is the vendor's money and part of the deposit, so it is added back to
what the vendor receives.

**Order dependency removed.** Because the release has its own field, `deposit.total_amount` is never mutated.
Under legacy, zeroing `OptionExerciseAmt` for a non-stakeholding matter also corrupted
`PROPDEPOSIT = OptionAmt + OptionExerciseAmt`, making the deposit line depend on evaluation order. That defect is
not migrated.

### CALC-021 — Vendor completion-account total

| | |
|---|---|
| **Name** | Total payable to the vendor on completion |
| **Applies to** | F055 |
| **Required inputs** | `completion_account.vendor.proceeds_before_apportionments`, `apportionments.property_tax.amount`, `apportionments.maintenance.amount`, `stakeholder_monies.release_amount` |
| **Output** | `completion_account.vendor.net_proceeds` |
| **Formula** | `= proceeds_before_apportionments + apportionments.property_tax.amount + apportionments.maintenance.amount + stakeholder_monies.release_amount` |
| **Preconditions** | CALC-019 and CALC-020 complete |
| **Missing input** | `ZERO()` semantics |
| **Rounding** | Sum of rounded line items — must equal the printed lines (`TA-3`) |
| **Override** | No |
| **Legacy** | `CompletionTotal` = `ZERO(CalculateCompTemp1) + ZERO(PropTaxApportion) + ZERO(MaintenanceApportion) + ZERO(OptionExerciseAmt)` |
| **Rule** | AMR-008, AMR-017 |
| **Example** | 182,000.00 + 1,088.71 + 406.45 + 24,000.00 = **207,495.16** |

### CALC-022 — Purchaser completion-account total

| | |
|---|---|
| **Name** | Balance payable by the purchaser on completion |
| **Applies to** | F050 |
| **Required inputs** | `sale.price_amount`, `gst.amount`, `deposit.total_amount`, `tenancy.security_deposit_amount`, `apportionments.rent.amount`, `apportionments.property_tax.amount`, `apportionments.maintenance.amount` |
| **Output** | `completion_account.purchaser.price_less_credits`, then `completion_account.purchaser.balance_payable` |
| **Formula** | `price_less_credits = sale.price_amount + gst.amount − deposit.total_amount − tenancy.security_deposit_amount − apportionments.rent.amount`; `balance_payable = price_less_credits + apportionments.property_tax.amount + apportionments.maintenance.amount` |
| **Preconditions** | None — deducted terms may be zero |
| **Missing input** | `ZERO()` semantics |
| **Rounding** | Sum of rounded line items — must equal the printed lines (`TA-3`) |
| **Override** | No |
| **Legacy** | `SALESLESSRENTETC` = `ZERO(PropPrice) + ZERO(GST) − ZERO(PROPDEPOSIT) − ZERO(TenantDeposit) − ZERO(RentApportion)`; `PurCompletionTotal` = `ZERO(SALESLESSRENTETC) + ZERO(PropTaxApportion) + ZERO(MaintenanceApportion)` |
| **Rule** | AMR-017 |
| **Example** | 500,000.00 + 0.00 − 25,000.00 − 0.00 − 0.00 = 475,000.00; + 1,088.71 + 406.45 = **476,495.16** |

The purchaser's account carries **no** vendor deductions — no CPF, redemption, agent commission, solicitor's
bills or stakeholding release.

---

## 9. Presentation derivations

Included only because the document bodies depend on them. They produce no money and no dates.

### CALC-023 — Party counts and number agreement

| | |
|---|---|
| **Name** | Party count and plural flag |
| **Applies to** | F010, F011 (number agreement); F060, `info` (counts only) |
| **Required inputs** | `vendors[]`, `purchasers[]` |
| **Output** | `vendors.count`, `purchasers.count`, `vendors.is_plural`, `purchasers.is_plural` |
| **Formula** | `count = length(list)`; `is_plural = count > 1` |
| **Preconditions** | Each list has at least one entry |
| **Missing input** | Empty list blocks — a matter cannot have no vendor or no purchaser |
| **Rounding** | n/a |
| **Override** | No — counts are list lengths, never inputs |
| **Legacy** | `VenNumber`, `PurNumber` as answered inputs bounding a repeat (`LIMIT VenNumber`), with `«IF VenNumber = 1»I«ELSE»We«END IF»` and equivalents. The `VENCLEANUPCOMP` / `PURCLEANUPCOMP` row-blanking computations have no counterpart once the list is variable-length |
| **Rule** | AMR-021 |
| **Example** | Two vendors → `vendors.count` **2**, `vendors.is_plural` **true** |

One derived flag replaces roughly nineteen repeated conditionals in F010. F055 has no party wording at all and
F060 has no number agreement — both preserved as they are (`AMR-002`).

### CALC-024 — Joined party names

| | |
|---|---|
| **Name** | Joined party names |
| **Applies to** | F010, F011, F060 |
| **Required inputs** | `vendors[].name`, `purchasers[].name` |
| **Output** | `vendors.names_joined`, `purchasers.names_joined` |
| **Formula** | Join in list order: one name alone; two joined by " and "; three or more separated by ", " with " and " before the last |
| **Preconditions** | At least one name |
| **Missing input** | A blank name blocks — a party recital cannot omit a party |
| **Rounding** | n/a |
| **Override** | No |
| **Legacy** | `VENNAMECOMP`, `PURNAMECOMP` (F010, F011) and `VENAMECOMP` (F060, missing an `N` — same concept), each `REPEAT … FORMAT "A, B and C"`. F010 additionally uses the join-format repeat `«REPEAT Purchaser Details:A, B, & C»` |
| **Rule** | AMR-021, TA-5 |
| **Example** | `["Tan Ah Kow", "Lim Bee Choo"]` → **"Tan Ah Kow and Lim Bee Choo"** |

### CALC-025 — Joined vendor address (F010 only)

| | |
|---|---|
| **Name** | Flattened vendor address |
| **Applies to** | F010 |
| **Required inputs** | `vendors[].address` |
| **Output** | `vendors.addresses_joined` |
| **Formula** | Replace each line break in the address with ", " |
| **Preconditions** | An address is present |
| **Missing input** | Blocks — F010's recital prints it inline |
| **Rounding** | n/a |
| **Override** | No |
| **Legacy** | `VENADDCOMP` = `REPLACE(VenAdd, "\l", ", ")` |
| **Rule** | AMR-021, TA-5 |
| **Example** | `"12 Orchard Road\n#05-01\nSingapore 238888"` → **"12 Orchard Road, #05-01, Singapore 238888"** |

F011 prints the address inside its party repeat instead and needs no equivalent. That difference is not
reconciled (`AMR-018`).

---

## 10. Coverage map

| Required calculation | Calculation ID |
|---|---|
| 1. Option expiry from option date + period | CALC-001 |
| 2. Option period from option date + expiry | CALC-002 |
| 3. Completion date from exercise date + period | CALC-003 |
| 4. Internal elapsed completion duration | CALC-004 |
| 5. Deposit from price × deposit % | CALC-005 |
| 6. Amount payable on exercise = deposit − option fee | CALC-006 |
| 7. Total deposit representation | CALC-007 |
| 8. GST amount | CALC-008 |
| 9. Apportionment start = completion + 1 day | CALC-009 |
| 10. Month/fraction decomposition | CALC-012 (with CALC-010 `[B]`, CALC-011 monthly) |
| 11. Rent apportionment | CALC-013 |
| 12. Property tax apportionment | CALC-014 |
| 13. Maintenance / MCST apportionment | CALC-015 |
| 14. Purchaser completion-account total | CALC-022 |
| 15. Vendor completion-account total | CALC-021 |
| 16. Stakeholder add-back in F055 | CALC-020 |
| 17. CPF refund total | CALC-016 |
| 18. Loan redemption total | CALC-017 |
| 19. Combined deductions / additions in F055 | CALC-019 |
| 20. Joined names / singular-plural | CALC-023, CALC-024 (and CALC-025, F010 only) |
| — supporting: billing period end date | CALC-010 |
| — supporting: monthly amount per line | CALC-011 |
| — supporting: agent commission (no derivation) | CALC-018 |

**Evaluation order.** CALC-009 depends on CALC-003 or CALC-004; CALC-012 on CALC-009 and CALC-010; CALC-013 to
CALC-015 on CALC-011 and CALC-012; CALC-019 on CALC-007, CALC-008, CALC-013, CALC-016, CALC-017, CALC-018;
CALC-021 on CALC-019, CALC-014, CALC-015, CALC-020; CALC-022 on CALC-007, CALC-008 and all three apportionments.
No calculation writes to an input, so the order is a dependency graph, not an assignment sequence — the
legacy order-dependency described at CALC-020 cannot recur.

---

## 11. Resolved technical decisions

The three ambiguities previously recorded here are closed by project decision. Each is now a binding technical
assumption, recorded in [`docs/approved-migration-rules.md`](../../../docs/approved-migration-rules.md) so the
choice stays visible.

**C-1 (closed) — apportionment where the billing period does not contain the completion date.** `[B] < [A]` is
**invalid input**. The calculation is blocked and correction of the period start date is requested. No negative
apportionment, no silent zero, no silent roll-forward to the next billing period. This is a validation guard
around the approved method, not a change to it. See CALC-012 and `TA-9`.

**C-2 (closed) — agent commission with both a rate and an amount.** The two fields are independent inputs and
neither is derived from the other. F010/F011 use the rate for their existing clause wording; F055 uses the
amount as the actual deduction, and an entered amount is authoritative. When both are present both stand as
entered. See CALC-018 and `TA-8`.

**C-3 (closed) — the accounts' deposit figure.** `deposit.total_amount` is the **contractual** deposit, whether
entered directly or derived from price × percentage, and it is the figure the completion accounts use. No
separate "amount actually received" field is created. See CALC-007 and `TA-7`.

## 12. Blocking assessment

**No ambiguity remains that prevents faithful migration.** Every calculation above has a defined formula,
precondition, missing-input behaviour, rounding rule and override rule, and each is traceable to a canonical
legacy computation or an approved rule.

Two boundaries are worth restating, because they are limits of the approved scope rather than gaps:

- **CPF refund and loan redemption amounts are inputs.** Nothing derives them from balances, accrued interest or
  lender statements (CALC-016, CALC-017).
- **F010 and F011 may calculate differently where their source rules differ.** They are mutually exclusive
  workflows; no divergence between them is reconciled (`AMR-018`).
