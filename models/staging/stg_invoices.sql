select
    invoice_id,
    customer_id,
    cast(invoice_date as date) as invoice_date,
    cast(due_date as date) as due_date,
    cast(invoice_amount as decimal(18, 2)) as invoice_amount
from {{ source('raw', 'invoices') }}
