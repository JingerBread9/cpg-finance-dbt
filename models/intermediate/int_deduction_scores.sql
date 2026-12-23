with deductions as (
    select * from {{ ref('fct_deductions') }}
),

medians as (
    select
        customer_id,
        median(deduction_pct) as median_pct
    from deductions
    group by customer_id
),

spreads as (
    select
        deductions.customer_id,
        median(abs(deductions.deduction_pct - medians.median_pct)) as mad_pct
    from deductions
    inner join medians on deductions.customer_id = medians.customer_id
    group by deductions.customer_id
)

select
    deductions.deduction_id,
    deductions.deduction_pct,
    medians.median_pct,
    -- 1.4826 puts the MAD on the same scale as a standard deviation
    (deductions.deduction_pct - medians.median_pct)
        / nullif(1.4826 * spreads.mad_pct, 0) as robust_score
from deductions
inner join medians on deductions.customer_id = medians.customer_id
inner join spreads on deductions.customer_id = spreads.customer_id
