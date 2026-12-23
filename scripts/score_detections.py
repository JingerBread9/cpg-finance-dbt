"""Compare what the dbt models flagged with the problems planted in the data.

Run after `dbt build`. The dbt models never read the answer key.
"""
from pathlib import Path

import duckdb

ROOT = Path(__file__).resolve().parents[1]
KEY = ROOT / "data" / "answer_key" / "injected_issues.csv"

QUERY = f"""
with planted as (
    select record_id, issue_type
    from read_csv('{KEY}')
    where issue_type <> 'gl_posting_error'  -- covered by a dbt test instead
),

flagged as (
    select
        payment_id as record_id,
        case match_status
            when 'partial' then 'partial_payment'
            when 'duplicate' then 'duplicate_payment'
            when 'matched_by_amount' then 'missing_reference'
            when 'unmatched' then 'unidentified_payment'
            else match_status
        end as issue_type
    from fct_cash_application
    where match_status not in ('exact', 'net_of_deduction', 'final_installment')

    union all

    select record_id, anomaly_type
    from fct_anomalies
    where anomaly_type in ('oversized_deduction', 'unexplained_deduction')
)

select
    coalesce(planted.issue_type, flagged.issue_type) as issue_type,
    count(planted.record_id) as planted,
    count(flagged.record_id) as flagged,
    count(*) filter (where planted.record_id = flagged.record_id) as correct
from planted
full outer join flagged
    on planted.record_id = flagged.record_id
    and planted.issue_type = flagged.issue_type
group by 1
order by 1
"""

with duckdb.connect(str(ROOT / "cpg_finance.duckdb"), read_only=True) as con:
    rows = con.execute(QUERY).fetchall()

print(f"{'issue':<24}{'planted':>8}{'flagged':>8}{'correct':>8}")
for issue, planted, flagged, correct in rows:
    print(f"{issue:<24}{planted:>8}{flagged:>8}{correct:>8}")
