select
    customer_id,
    customer_name,
    channel,
    payment_terms_days
from {{ ref('stg_customers') }}
