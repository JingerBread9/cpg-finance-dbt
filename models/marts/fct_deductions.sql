select
    deductions.deduction_id,
    deductions.customer_id,
    deductions.invoice_id,
    deductions.deduction_date,
    deductions.deduction_amount,
    invoices.invoice_amount,
    deductions.deduction_amount / invoices.invoice_amount as deduction_pct,
    deductions.reason_code,
    coalesce(reasons.reason_category, 'Unexplained') as reason_category,
    deductions.reason_code is null as is_unexplained
from {{ ref('stg_deductions') }} as deductions
inner join {{ ref('stg_invoices') }} as invoices
    on deductions.invoice_id = invoices.invoice_id
left join {{ ref('deduction_reason_codes') }} as reasons
    on deductions.reason_code = reasons.reason_code
