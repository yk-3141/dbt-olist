with order_items as (

    select * from {{ ref('stg_order_items') }}

),

products as (

    select * from {{ ref('stg_products') }}

),

sellers as (

    select * from {{ ref('stg_sellers') }}

),

orders as (

    select * from {{ ref('stg_orders') }}

),

joined as (

    select
        oi.order_item_key,
        oi.order_id,
        oi.order_item_id,

        oi.product_id,
        oi.seller_id,

        oi.item_price,
        oi.freight_price,
        oi.item_total,

        p.category_name,

        s.state as seller_state,

        o.customer_id,
        o.order_status,
        o.purchase_date,
        o.purchased_at,
        o.delivered_at,
        o.estimated_delivery_at,

        datediff('day', o.purchased_at, o.delivered_at)          as delivery_days,
        datediff('day', o.estimated_delivery_at, o.delivered_at) as delivery_delay_days

    from order_items as oi
    left  join products as p on oi.product_id = p.product_id
    left  join sellers  as s on oi.seller_id  = s.seller_id
    inner join orders   as o on oi.order_id   = o.order_id

)

select * from joined