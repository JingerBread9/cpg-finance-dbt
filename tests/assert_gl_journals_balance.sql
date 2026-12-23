-- Every journal must have equal debits and credits.
select
    journal_id,
    sum(debit_amount) as debits,
    sum(credit_amount) as credits
from {{ ref('stg_gl_entries') }}
group by journal_id
having sum(debit_amount) <> sum(credit_amount)
