with seller_agg as (

    select
        seller_id,
        count(distinct order_id) as order_count,
        count(*)                 as item_count,
        sum(item_total)          as revenue,
        avg(delivery_days)       as avg_delivery_days,
        avg(delivery_delay_days) as avg_delay_days,
        avg(case when delivery_delay_days > 0 then 1 else 0 end) as late_rate
    from {{ ref('fct_order_items') }}
    where order_status = 'delivered'
    group by 1

)

select
    s.seller_id,
    s.state,
    s.city,

    a.order_count,
    a.item_count,
    a.revenue,
    a.avg_delivery_days,
    a.avg_delay_days,
    a.late_rate,

    case
        when a.late_rate <= 0.1 then 'good'
        when a.late_rate <= 0.3 then 'warning'
        else 'poor'
    end as delivery_rating

from {{ ref('stg_sellers') }} s
inner join seller_agg a on s.seller_id = a.seller_id