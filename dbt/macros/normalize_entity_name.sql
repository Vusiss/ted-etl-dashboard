{% macro normalize_entity_name(column) %}
    initcap(
        regexp_replace(
            regexp_replace(
                regexp_replace(
                    trim({{ column }}),
                    '[–—−‐‑‒]', '-', 'g'
                ),
                '[^\S ]', ' ', 'g'
            ),
            '\s{2,}', ' ', 'g'
        )
    )
{% endmacro %}
