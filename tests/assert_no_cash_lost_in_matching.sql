-- Total cash after matching must equal total cash received.
with received as (
    select count(*) as payments, sum(payment_amount) as amount
    from {{ ref('stg_payments') }}
),

matched as (
    select count(*) as payments, sum(payment_amount) as amount
    from {{ ref('fct_cash_application') }}
)

select
    received.amount as received_amount,
    matched.amount as matched_amount
from received
cross join matched
where received.payments <> matched.payments
    or received.amount <> matched.amount
