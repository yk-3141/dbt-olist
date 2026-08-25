{{ config(
    materialized         = 'incremental',
    unique_key           = 'order_item_key',
    incremental_strategy = 'merge',
    on_schema_change     = 'append_new_columns'
) }}

select
    order_item_key,
    order_id,
    order_item_id,

    product_id,
    seller_id,
    customer_id,

    category_name,
    seller_state,
    order_status,

    purchase_date,
    purchased_at,
    delivered_at,

    item_price,
    freight_price,
    item_total,

    delivery_days,
    {{ delivery_bucket('delivery_days') }} as delivery_bucket,
    
    delivery_delay_days

from {{ ref('int_order_items_enriched') }}

{% if is_incremental() %}

    -- 3日分のルックバックを設けて、遅れて届いたデータを取りこぼさない
    where purchase_date > (select dateadd(day, -3, max(purchase_date)) from {{ this }})

{% endif %}