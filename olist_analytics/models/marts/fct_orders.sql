with orders as (

    select * from {{ ref('stg_orders') }}

),

item_agg as (

    select
        order_id,
        count(*)           as item_count,
        sum(item_price)    as items_amount,
        sum(freight_price) as freight_amount,
        sum(item_total)    as order_amount
    from {{ ref('stg_order_items') }}
    group by 1

),

review_agg as (

    select
        order_id,
        avg(review_score) as review_score
    from {{ ref('stg_order_reviews') }}
    group by 1

),

final as (

    select
        o.order_id,
        o.customer_id,
        o.order_status,
        o.purchase_date,
        o.purchased_at,
        o.delivered_at,

        coalesce(i.item_count, 0)     as item_count,
        coalesce(i.items_amount, 0)   as items_amount,
        coalesce(i.freight_amount, 0) as freight_amount,
        coalesce(i.order_amount, 0)   as order_amount,

        p.total_payment,
        p.payment_count,
        p.max_installments,
        p.payment_types,

        r.review_score,

        datediff('day', o.purchased_at, o.delivered_at) as delivery_days

    from orders o
    left join item_agg i                            on o.order_id = i.order_id
    left join {{ ref('int_order_payments_agg') }} p on o.order_id = p.order_id
    left join review_agg r                          on o.order_id = r.order_id

)

select * from final