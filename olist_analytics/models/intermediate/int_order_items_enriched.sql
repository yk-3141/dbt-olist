    select
        -- キーと粒度
        oi.order_item_key,
        oi.order_id,
        oi.order_item_id,

        -- 参照キー
        oi.product_id,
        oi.seller_id,

        -- 金額
        oi.item_price,
        oi.freight_price,
        oi.item_total,

        -- 商品側の属性
        p.category_name,

        -- 出品者側の属性
        s.state as seller_state,

        -- 注文側の属性
        o.customer_id,          ← ここに1回だけ
        o.order_status,
        o.purchase_date,
        o.purchased_at,
        o.delivered_at,
        o.estimated_delivery_at,

        -- 派生指標
        datediff('day', o.purchased_at, o.delivered_at)          as delivery_days,
        datediff('day', o.estimated_delivery_at, o.delivered_at) as delivery_delay_days