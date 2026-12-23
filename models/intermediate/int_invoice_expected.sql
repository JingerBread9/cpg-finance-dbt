with invoices as (
    select * from {{ ref('stg_invoices') }}
),

deductions_by_invoice as (
    select
        invoice_id,
        sum(deduction_amount) as deduction_amount
    from {{ ref('stg_deductions') }}
    group by invoice_id
)

select
    invoices.invoice_id,
    invoices.customer_id,
    invoices.invoice_amount,
    coalesce(deductions_by_invoice.deduction_amount, 0) as deduction_amount,
    invoices.invoice_amount - coalesce(deductions_by_invoice.deduction_amount, 0) as expected_amount
from invoices
left join deductions_by_invoice
    on invoices.invoice_id = deductions_by_invoice.invoice_id
