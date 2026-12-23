with movements as (
    select
        date_trunc('month', invoice_date) as month_start,
        invoice_amount as billed,
        0 as deducted,
        0 as cash_applied
    from {{ ref('fct_invoices') }}

    union all

    select date_trunc('month', deduction_date), 0, deduction_amount, 0
    from {{ ref('fct_deductions') }}

    union all

    select date_trunc('month', payment_date), 0, 0, payment_amount
    from {{ ref('fct_cash_application') }}
    where is_applied
),

monthly as (
    select
        month_start,
        sum(billed) as billed,
        sum(deducted) as deducted,
        sum(cash_applied) as cash_applied
    from movements
    group by month_start
)

select
    month_start,
    billed,
    deducted,
    cash_applied,
    sum(billed - deducted - cash_applied) over (order by month_start) as closing_ar
from monthly
