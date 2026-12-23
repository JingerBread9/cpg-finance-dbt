with payments as (
    select * from {{ ref('int_payments_deduped') }}
),

invoices as (
    select * from {{ ref('int_invoice_expected') }}
),

-- invoices that no payment refers to
unreferenced_invoices as (
    select *
    from invoices
    where invoice_id not in (
        select invoice_id from payments where invoice_id is not null
    )
),

-- payments without a reference: accept only a single candidate invoice
inferred as (
    select
        payments.payment_id,
        min(unreferenced_invoices.invoice_id) as invoice_id
    from payments
    inner join unreferenced_invoices
        on payments.customer_id = unreferenced_invoices.customer_id
        and payments.payment_amount = unreferenced_invoices.expected_amount
    where payments.invoice_id is null
    group by payments.payment_id
    having count(*) = 1
),

resolved as (
    select
        payments.payment_id,
        payments.customer_id,
        payments.payment_date,
        payments.payment_amount,
        payments.is_duplicate,
        payments.invoice_id is null as is_missing_reference,
        coalesce(payments.invoice_id, inferred.invoice_id) as matched_invoice_id
    from payments
    left join inferred
        on payments.payment_id = inferred.payment_id
),

with_expected as (
    select
        resolved.*,
        invoices.deduction_amount,
        invoices.expected_amount,
        sum(case when resolved.is_duplicate then 0 else resolved.payment_amount end) over (
            partition by resolved.matched_invoice_id
            order by resolved.payment_date, resolved.payment_id
        ) as paid_to_date
    from resolved
    left join invoices
        on resolved.matched_invoice_id = invoices.invoice_id
)

select
    payment_id,
    customer_id,
    payment_date,
    payment_amount,
    matched_invoice_id,
    expected_amount,
    case
        when expected_amount is null then 'unmatched'
        when is_duplicate then 'duplicate'
        when is_missing_reference then 'matched_by_amount'
        when payment_amount = expected_amount and deduction_amount = 0 then 'exact'
        when payment_amount = expected_amount then 'net_of_deduction'
        when paid_to_date = expected_amount then 'final_installment'
        when abs(payment_amount - expected_amount) <= expected_amount * 0.05 then 'amount_mismatch'
        when payment_amount < expected_amount then 'partial'
        else 'overpayment'
    end as match_status
from with_expected
