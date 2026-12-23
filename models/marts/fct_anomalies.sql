with oversized_deductions as (
    select
        'oversized_deduction' as anomaly_type,
        deductions.deduction_id as record_id,
        deductions.customer_id,
        deductions.deduction_date as record_date,
        deductions.deduction_amount as amount,
        'Deduction is ' || round(100 * scores.deduction_pct, 1)
            || '% of the invoice; this retailer''s median is '
            || round(100 * scores.median_pct, 1) || '%' as reason
    from {{ ref('fct_deductions') }} as deductions
    inner join {{ ref('int_deduction_scores') }} as scores
        on deductions.deduction_id = scores.deduction_id
    where scores.robust_score > {{ var('anomaly_threshold') }}
),

unexplained_deductions as (
    select
        'unexplained_deduction' as anomaly_type,
        deduction_id as record_id,
        customer_id,
        deduction_date as record_date,
        deduction_amount as amount,
        'Retailer gave no reason code' as reason
    from {{ ref('fct_deductions') }}
    where is_unexplained
),

suspicious_payments as (
    select
        match_status || '_payment' as anomaly_type,
        payment_id as record_id,
        customer_id,
        payment_date as record_date,
        payment_amount as amount,
        case
            when match_status = 'duplicate'
                then 'Same retailer, invoice and amount within 7 days'
            else 'No invoice reference and no single invoice with this amount'
        end as reason
    from {{ ref('fct_cash_application') }}
    where match_status in ('duplicate', 'unmatched')
),

all_anomalies as (
    select * from oversized_deductions
    union all
    select * from unexplained_deductions
    union all
    select * from suspicious_payments
)

-- one record can be flagged for more than one reason
select
    record_id || ':' || anomaly_type as anomaly_id,
    *
from all_anomalies
