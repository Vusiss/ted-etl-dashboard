{% macro drop_warehouse_schemas() %}
    {#-
        Drop the dbt-managed warehouse schemas (staging + marts) so a test rebuild
        starts from a clean slate. The raw schema (dlt ingestion) is intentionally
        left untouched. Invoked via `dbt run-operation drop_warehouse_schemas`,
        e.g. from the Dagster `ted_clean_staging_marts` job.
    -#}
    {% set schemas = ['staging', 'marts'] %}
    {% if execute %}
        {% for schema in schemas %}
            {% do run_query('drop schema if exists ' ~ schema ~ ' cascade') %}
            {{ log('Dropped schema ' ~ schema ~ ' (cascade)', info=true) }}
        {% endfor %}
    {% endif %}
{% endmacro %}
