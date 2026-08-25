{% macro delivery_bucket(days_column) %}
    case
        when {{ days_column }} is null then 'unknown'
        when {{ days_column }} <= 3   then '01_0-3days'
        when {{ days_column }} <= 7   then '02_4-7days'
        when {{ days_column }} <= 14  then '03_8-14days'
        else '04_15days+'
    end
{% endmacro %}
