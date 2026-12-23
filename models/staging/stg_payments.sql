select
    payment_id,
    customer_id,
    cast(payment_date as date) as payment_date,
    nullif(upper(trim(invoice_reference)), '') as invoice_id,
    cast(payment_amount as decimal(18, 2)) as payment_amount
from {{ source('raw', 'payments') }}
