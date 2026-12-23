select
    deduction_id,
    customer_id,
    invoice_id,
    cast(deduction_date as date) as deduction_date,
    nullif(trim(reason_code), '') as reason_code,
    cast(deduction_amount as decimal(18, 2)) as deduction_amount
from {{ source('raw', 'deductions') }}
