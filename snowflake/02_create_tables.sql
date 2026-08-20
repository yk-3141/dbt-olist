-- テーブル作成

CREATE OR REPLACE TABLE OLIST.RAW.CUSTOMERS (
    customer_id               STRING,
    customer_unique_id        STRING,
    customer_zip_code_prefix  STRING,
    customer_city             STRING,
    customer_state            STRING
    
);

CREATE OR REPLACE TABLE OLIST.RAW.ORDERS (
    order_id     STRING,
    customer_id  STRING,
    order_status STRING,
    order_purchase_timestamp TIMESTAMP_NTZ,
    order_approved_at TIMESTAMP_NTZ,
    order_delivered_carrier_date TIMESTAMP_NTZ,
    order_delivered_customer_date TIMESTAMP_NTZ,
    order_estimated_delivery_date TIMESTAMP_NTZ   
);

CREATE OR REPLACE TABLE OLIST.RAW.ORDER_PAYMENTS(
    order_id STRING,
    payment_sequential NUMBER,
    payment_type STRING,
    payment_installments NUMBER,
    payment_value NUMBER(12, 2)
);

CREATE OR REPLACE TABLE OLIST.RAW.ORDER_REVIEWS(
    review_id STRING,
    order_id STRING,
    review_score NUMBER,
    review_comment_title STRING,
    review_comment_massage STRING,
    review_creation_date TIMESTAMP_NTZ,
    review_answer_timestamp TIMESTAMP_NTZ
);

CREATE OR REPLACE TABLE OLIST.RAW.PRODUCTS (
    product_id STRING,
    product_category_name STRING,
    product_name_lenght NUMBER,
    product_description_lengtht NUMBER,
    product_photos_qty NUMBER,
    product_weight_g NUMBER,
    product_length_cm NUMBER,
    product_height_cm NUMBER,
    product_width_cm NUMBER
);

CREATE OR REPLACE TABLE OLIST.RAW.SELLERS (
    seller_id STRING,
    seller_zip_code_prefix STRING,
    seller_city STRING,
    seller_state STRING
);

CREATE OR REPLACE TABLE OLIST.RAW.GEOLOCATION (
    geolocation_zip_code_prefix STRING,
    geolocation_lat FLOAT,
    geolocation_lng FLOAT,
    geolocation_city STRING,
    geolocation_state STRING
);

CREATE OR REPLACE TABLE OLIST.RAW.ORDER_ITEMS (
    order_id STRING,
    order_item_id NUMBER,
    product_id STRING,
    seller_id STRING,
    shipping_limit_date TIMESTAMP_NTZ,
    price NUMBER(12, 2),
    freight_value NUMBER(12, 2)
);

CREATE OR REPLACE TABLE OLIST.RAW.CATEGORY_TRANSLATION (
    product_category_name STRING,
    product_category_name_english STRING
);