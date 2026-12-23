with payments as (
    select * from {{ ref('stg_payments') }}
),

with_previous as (
    select
        *,
        lag(payment_date) over (
            partition by customer_id, invoice_id, payment_amount
            order by payment_date, payment_id
        ) as previous_payment_date
    from payments
)

select
    payment_id,
    customer_id,
    payment_date,
    invoice_id,
    payment_amount,
    coalesce(
        invoice_id is not null
        and payment_date - previous_payment_date <= 7,
        false
    ) as is_duplicate
from with_previous
