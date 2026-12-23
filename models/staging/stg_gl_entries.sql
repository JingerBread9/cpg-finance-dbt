select
    gl_entry_id,
    journal_id,
    cast(posting_date as date) as posting_date,
    cast(account_code as integer) as account_code,
    account_name,
    cast(debit_amount as decimal(18, 2)) as debit_amount,
    cast(credit_amount as decimal(18, 2)) as credit_amount,
    source_document_id
from {{ source('raw', 'gl_entries') }}
