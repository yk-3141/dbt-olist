{% snapshot snap_orders %}

{{
    config(
        schema='snapshots',
        unique_key='order_id',
        strategy='check',
        check_cols=['order_status']
    )
}}

select
    order_id,
    customer_id,
    order_status,
    order_purchase_timestamp,
    order_approved_at,
    order_delivered_customer_date,
    order_estimated_delivery_date
from {{ source('olist_raw', 'orders') }}

{% endsnapshot %}
