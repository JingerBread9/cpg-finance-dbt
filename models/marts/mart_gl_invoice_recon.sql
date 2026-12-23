with gl as (
    select
        date_trunc('month', posting_date) as month_start,
        sum(credit_amount - debit_amount) as gl_revenue
    from {{ ref('stg_gl_entries') }}
    where account_code = 4000
    group by 1
),

invoiced as (
    select
        date_trunc('month', invoice_date) as month_start,
        sum(invoice_amount) as invoiced_revenue
    from {{ ref('stg_invoices') }}
    group by 1
)

select
    coalesce(gl.month_start, invoiced.month_start) as month_start,
    coalesce(gl.gl_revenue, 0) as gl_revenue,
    coalesce(invoiced.invoiced_revenue, 0) as invoiced_revenue,
    coalesce(gl.gl_revenue, 0) - coalesce(invoiced.invoiced_revenue, 0) as variance
from gl
full outer join invoiced on gl.month_start = invoiced.month_start
