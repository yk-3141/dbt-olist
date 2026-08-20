select
    order_id,
    payment_sequential,
    payment_type,
    payment_installments as installments,
    payment_value        as payment_amount
from {{ source('olist_raw', 'order_payments') }}