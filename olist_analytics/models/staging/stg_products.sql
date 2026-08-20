with source as (
    select * from {{source('olist_raw', 'products')}}
),
translation as (
    select * from {{source('olist_raw', 'category_translation' )}}   
),

renamed as (
    select
        s.product_id,
        s.product_category_name as category_name_pt,
        coalesce(t.product_category_name_english, 'unknown') as category_name,
        s.product_weight_g as weight_g,
        s.product_length_cm as length_cm,
        s.product_height_cm as height_cm,
        s.product_width_cm as width_cm,
        s.product_photos_qty as photos_qty
    from source s
    left join translation t
        on s.product_category_name = t.product_category_name       
)
select * from renamed