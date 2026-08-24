with customers as (

    select * from {{ ref('stg_customers') }}

),

order_stats as (

    select
        customer_id,
        count(*)           as order_count,
        min(purchase_date) as first_order_date,
        max(purchase_date) as last_order_date
    from {{ ref('stg_orders') }}
    group by 1

),

final as (

    select
        c.customer_id,
        c.customer_unique_id,
        c.city,
        c.state,

        coalesce(o.order_count, 0) as order_count,
        o.first_order_date,
        o.last_order_date,

        case when coalesce(o.order_count, 0) > 1
             then true else false
        end as is_repeat_customer

    from customers c
    left join order_stats o on c.customer_id = o.customer_id

)

select * from final