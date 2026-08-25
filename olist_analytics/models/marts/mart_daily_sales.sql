
select
    purchase_date,
    category_name,
    seller_state,

    count(distinct order_id) as order_count,
    count(*)                 as item_count,
    sum(item_total)          as revenue,
    avg(item_total)          as avg_item_value,
    avg(delivery_days)       as avg_delivery_days,

    avg(case when delivery_delay_days > 0 then 1 else 0 end) as late_delivery_rate

from {{ ref('fct_order_items') }}
where order_status = 'delivered'
group by 1, 2, 3