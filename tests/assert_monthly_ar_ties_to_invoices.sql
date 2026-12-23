-- The last monthly closing balance must equal the sum of open invoice balances.
with monthly as (
    select closing_ar
    from {{ ref('mart_ar_monthly') }}
    order by month_start desc
    limit 1
),

by_invoice as (
    select sum(open_balance) as open_balance
    from {{ ref('fct_invoices') }}
)

select
    monthly.closing_ar,
    by_invoice.open_balance
from monthly
cross join by_invoice
where monthly.closing_ar <> by_invoice.open_balance
