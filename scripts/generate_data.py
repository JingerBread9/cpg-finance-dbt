"""Generate synthetic finance data for a fictional CPG brand (calendar year 2025).

Outputs
  data/raw/*.csv                       inputs for dbt
  data/answer_key/injected_issues.csv  problems planted on purpose (never read by dbt)

All money is handled in integer cents to avoid floating point errors.
"""
import csv
import random
from datetime import date, timedelta
from pathlib import Path

rng = random.Random(42)  # fixed seed: same data on every run

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "data" / "raw"
KEY = ROOT / "data" / "answer_key"

YEAR_START = date(2025, 1, 1)
AS_OF = date(2025, 12, 31)  # nothing after this date exists yet
N_INVOICES = 1200
GL_ERROR_MONTH = 9          # one September invoice is posted wrong in the GL

# id, name, channel, payment terms, share of invoices with a deduction, typical deduction %
CUSTOMERS = [
    ("C001", "Harvest Lane Markets", "Grocery", 30, 0.25, 0.04),
    ("C002", "BlueCart Superstores", "Mass", 60, 0.45, 0.07),
    ("C003", "Northgate Grocers", "Grocery", 30, 0.20, 0.03),
    ("C004", "Pantry Depot Club", "Club", 45, 0.35, 0.06),
    ("C005", "Greenleaf Naturals", "Natural", 30, 0.30, 0.05),
    ("C006", "QuickStop Convenience", "Convenience", 15, 0.10, 0.03),
    ("C007", "Summit Foods Distribution", "Distributor", 45, 0.40, 0.08),
    ("C008", "Cartwheel Online", "Ecommerce", 30, 0.15, 0.04),
]
REASON_CODES = ["PROMO", "SHORT", "DAMAGE", "LATE", "PRICE"]
REASON_WEIGHTS = [45, 20, 15, 10, 10]

# How each invoice gets paid. Whatever is left over is a clean payment.
PAYMENT_SCENARIOS = {
    "partial_payment": 0.05,
    "amount_mismatch": 0.03,
    "missing_reference": 0.04,
    "duplicate_payment": 0.02,
    "never_paid": 0.02,
}
N_UNIDENTIFIED_PAYMENTS = 8

invoices, payments, deductions, issues = [], [], [], []


def money(cents):
    return f"{cents / 100:.2f}"


def pick_scenario():
    roll = rng.random()
    for name, share in PAYMENT_SCENARIOS.items():
        if roll < share:
            return name
        roll -= share
    return "clean"


def add_payment(customer_id, paid_on, reference, cents, issue=None):
    if paid_on <= AS_OF:
        payments.append({"customer_id": customer_id, "date": paid_on,
                         "reference": reference, "cents": cents, "issue": issue})


def messy(reference):
    """Remittance files are typed by people: some references are lowercase or padded."""
    return f" {reference.lower()} " if rng.random() < 0.05 else reference


def build_invoices():
    days = sorted(rng.randrange(365) for _ in range(N_INVOICES))
    for number, day in enumerate(days, start=1):
        customer = rng.choice(CUSTOMERS)
        invoiced_on = YEAR_START + timedelta(days=day)
        invoices.append({
            "invoice_id": f"INV-{number:05d}",
            "customer": customer,
            "date": invoiced_on,
            "due": invoiced_on + timedelta(days=customer[3]),
            "cents": rng.randint(150_000, 4_500_000),  # $1,500 to $45,000
        })


def build_payments_and_deductions():
    for inv in invoices:
        customer_id, _, _, _, deduction_share, deduction_pct = inv["customer"]
        scenario = pick_scenario()
        if scenario == "never_paid":
            continue

        paid_on = inv["due"] + timedelta(days=rng.randint(-5, 12))
        expected = inv["cents"]

        # The retailer takes the deduction when it pays, so both share a date.
        # Mismatched payments get no deduction: the gap must stay unexplained.
        if scenario != "amount_mismatch" and rng.random() < deduction_share and paid_on <= AS_OF:
            pct, issue = deduction_pct * rng.uniform(0.6, 1.4), None
            reason = rng.choices(REASON_CODES, REASON_WEIGHTS)[0]
            roll = rng.random()
            if roll < 0.04:
                pct, issue = rng.uniform(0.30, 0.50), "oversized_deduction"
            elif roll < 0.12:
                reason, issue = "", "unexplained_deduction"
            cents = round(inv["cents"] * pct)
            expected -= cents
            deductions.append({"customer_id": customer_id, "invoice_id": inv["invoice_id"],
                               "date": paid_on, "reason": reason, "cents": cents, "issue": issue})

        reference = messy(inv["invoice_id"])
        if scenario == "partial_payment":
            first = round(expected * rng.uniform(0.40, 0.80))
            add_payment(customer_id, paid_on, reference, first, scenario)
            if rng.random() < 0.5:  # half of them pay the rest later
                add_payment(customer_id, paid_on + timedelta(days=rng.randint(15, 40)),
                            reference, expected - first)
        elif scenario == "amount_mismatch":
            gap = round(expected * rng.uniform(0.01, 0.03)) * rng.choice([-1, -1, 1])
            add_payment(customer_id, paid_on, reference, expected + gap, scenario)
        elif scenario == "missing_reference":
            add_payment(customer_id, paid_on, "", expected, scenario)
        else:
            add_payment(customer_id, paid_on, reference, expected)
            if scenario == "duplicate_payment":
                add_payment(customer_id, paid_on + timedelta(days=rng.randint(1, 5)),
                            reference, expected, scenario)

    for _ in range(N_UNIDENTIFIED_PAYMENTS):  # cash that belongs to no invoice
        add_payment(rng.choice(CUSTOMERS)[0], YEAR_START + timedelta(days=rng.randrange(30, 365)),
                    "", rng.randint(150_000, 4_500_000), "unidentified_payment")


def assign_ids(rows, prefix, record_type):
    """Number rows by date, then log planted issues under the final id."""
    rows.sort(key=lambda r: r["date"])
    for number, row in enumerate(rows, start=1):
        row["id"] = f"{prefix}-{number:05d}"
        if row["issue"]:
            issues.append([record_type, row["id"], row["issue"]])


def swap_first_digits(cents):
    """Classic keying error: 1234 becomes 2134."""
    s = str(cents)
    return int(s[1] + s[0] + s[2:])


def build_gl():
    lines = []

    def post(posted_on, source_id, debit_account, credit_account, cents):
        journal_id = f"JE-{len(lines) // 2 + 1:05d}"
        for (code, name), debit, credit in ((debit_account, cents, 0), (credit_account, 0, cents)):
            lines.append([f"GL-{len(lines) + 1:06d}", journal_id, posted_on, code, name,
                          money(debit), money(credit), source_id])

    cash, ar = (1000, "Cash"), (1200, "Accounts Receivable")
    revenue, contra = (4000, "Gross Revenue"), (4100, "Customer Deductions")

    wrong = rng.choice([i for i in invoices if i["date"].month == GL_ERROR_MONTH
                        and "0" != str(i["cents"])[1] != str(i["cents"])[0]])
    issues.append(["invoice", wrong["invoice_id"], "gl_posting_error"])

    for inv in invoices:
        cents = swap_first_digits(inv["cents"]) if inv is wrong else inv["cents"]
        post(inv["date"], inv["invoice_id"], ar, revenue, cents)
    for p in payments:
        post(p["date"], p["id"], cash, ar, p["cents"])
    for d in deductions:
        post(d["date"], d["id"], contra, ar, d["cents"])
    return lines


def write_csv(path, header, rows):
    path.parent.mkdir(parents=True, exist_ok=True)
    with open(path, "w", newline="") as f:
        writer = csv.writer(f, lineterminator="\n")
        writer.writerow(header)
        writer.writerows(rows)
    print(f"{path.relative_to(ROOT)}: {len(rows)} rows")


def main():
    build_invoices()
    build_payments_and_deductions()
    assign_ids(payments, "PAY", "payment")
    assign_ids(deductions, "DED", "deduction")
    gl_lines = build_gl()

    write_csv(RAW / "customers.csv",
              ["customer_id", "customer_name", "channel", "payment_terms_days"],
              [c[:4] for c in CUSTOMERS])
    write_csv(RAW / "invoices.csv",
              ["invoice_id", "customer_id", "invoice_date", "due_date", "invoice_amount"],
              [[i["invoice_id"], i["customer"][0], i["date"], i["due"], money(i["cents"])]
               for i in invoices])
    write_csv(RAW / "payments.csv",
              ["payment_id", "customer_id", "payment_date", "invoice_reference", "payment_amount"],
              [[p["id"], p["customer_id"], p["date"], p["reference"], money(p["cents"])]
               for p in payments])
    write_csv(RAW / "deductions.csv",
              ["deduction_id", "customer_id", "invoice_id", "deduction_date", "reason_code",
               "deduction_amount"],
              [[d["id"], d["customer_id"], d["invoice_id"], d["date"], d["reason"], money(d["cents"])]
               for d in deductions])
    write_csv(RAW / "gl_entries.csv",
              ["gl_entry_id", "journal_id", "posting_date", "account_code", "account_name",
               "debit_amount", "credit_amount", "source_document_id"], gl_lines)
    write_csv(KEY / "injected_issues.csv", ["record_type", "record_id", "issue_type"], issues)


if __name__ == "__main__":
    main()
