-- GL revenue should equal invoiced revenue every month.
-- Warn only: a variance needs an accountant to review it, not a stopped pipeline.
{{ config(severity = 'warn') }}

select *
from {{ ref('mart_gl_invoice_recon') }}
where variance <> 0
