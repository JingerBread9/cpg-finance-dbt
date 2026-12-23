with billed as (
    select customer_id, sum(invoice_amount) as billed_amount
    from {{ ref('fct_invoices') }}
    group by customer_id
),

deducted as (
    select
        customer_id,
        count(*) as deduction_count,
        sum(deduction_amount) as deduction_amount,
        sum(case when reason_category = 'Trade' then deduction_amount else 0 end) as trade_amount,
        sum(case when is_unexplained then deduction_amount else 0 end) as unexplained_amount
    from {{ ref('fct_deductions') }}
    group by customer_id
)

select
    customers.customer_id,
    customers.customer_name,
    customers.channel,
    billed.billed_amount,
    coalesce(deducted.deduction_count, 0) as deduction_count,
    coalesce(deducted.deduction_amount, 0) as deduction_amount,
    coalesce(deducted.trade_amount, 0) as trade_amount,
    coalesce(deducted.unexplained_amount, 0) as unexplained_amount,
    coalesce(deducted.deduction_amount, 0) / billed.billed_amount as deduction_rate
from {{ ref('dim_customers') }} as customers
inner join billed on customers.customer_id = billed.customer_id
left join deducted on customers.customer_id = deducted.customer_id
