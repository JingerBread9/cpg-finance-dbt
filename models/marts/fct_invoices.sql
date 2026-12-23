with cash_by_invoice as (
    select
        matched_invoice_id as invoice_id,
        sum(payment_amount) as cash_applied
    from {{ ref('fct_cash_application') }}
    where is_applied
    group by matched_invoice_id
),

balances as (
    select
        invoices.invoice_id,
        invoices.customer_id,
        invoices.invoice_date,
        invoices.due_date,
        expected.invoice_amount,
        expected.deduction_amount,
        coalesce(cash_by_invoice.cash_applied, 0) as cash_applied,
        expected.expected_amount - coalesce(cash_by_invoice.cash_applied, 0) as open_balance
    from {{ ref('stg_invoices') }} as invoices
    inner join {{ ref('int_invoice_expected') }} as expected
        on invoices.invoice_id = expected.invoice_id
    left join cash_by_invoice
        on invoices.invoice_id = cash_by_invoice.invoice_id
)

select
    *,
    case
        when open_balance = 0 then 'paid'
        when open_balance < 0 then 'overpaid'
        when cash_applied > 0 then 'partially_paid'
        else 'open'
    end as invoice_status,
    open_balance > 0 and due_date < cast('{{ var("as_of_date") }}' as date) as is_overdue
from balances
