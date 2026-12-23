select
    payment_id,
    customer_id,
    payment_date,
    payment_amount,
    matched_invoice_id,
    match_status,
    match_status not in ('unmatched', 'duplicate') as is_applied,
    match_status in (
        'exact', 'net_of_deduction', 'matched_by_amount', 'final_installment'
    ) as is_clean_match
from {{ ref('int_payments_matched') }}
