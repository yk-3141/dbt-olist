with payments as (

    select * from {{ref('stg_order_payments')}}

),

aggregated as (

    select
        order_id,

        sum(payment_amount) as total_payment,
        count(*) as payment_count,
        max(installments) as max_installments,

        listagg(distinct payment_type, ',')
            within group (order by payment_type) as payment_types

    from payments
    group by 1
)

select * from aggregated