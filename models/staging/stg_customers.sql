select
    customer_id,
    customer_name,
    channel,
    cast(payment_terms_days as integer) as payment_terms_days
from {{ source('raw', 'customers') }}
