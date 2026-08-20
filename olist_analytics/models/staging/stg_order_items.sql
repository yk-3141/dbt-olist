with source as (

    select * from {{ source('olist_raw', 'order_items') }}

)

select
    {{ dbt_utils.generate_surrogate_key(['order_id', 'order_item_id']) }} as order_item_key,

    order_id,
    order_item_id,
    product_id,
    seller_id,

    shipping_limit_date   as shipping_limit_at,
    price                 as item_price,
    freight_value         as freight_price,
    price + freight_value as item_total

from source