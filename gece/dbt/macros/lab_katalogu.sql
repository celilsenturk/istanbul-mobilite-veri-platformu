{#- Lab kataloğu (Polaris) için materyalizasyonlar. Modeller bu dosyayı değiştirmeden kullanır.

    dbt bir tabloyu önce geçici bir adla kurar; kurulum başarılı olursa eski tabloyu kaldırır ve yeni tabloya eskinin
    adını verir. Kurulum yarıda kalırsa eski tablo yerinde durur. Lab kataloğu bu yolu iki noktada farklı yürütür:
    - Yeniden adlandırılan bir tablonun dosyaları ilk kurulduğu klasörde kalır. Geçici ad bu yüzden her çalıştırmada
      farklıdır: tablo_adi__dbt_tmp_YYYYAAGGSSDDSS.
    - Katalog DROP ... CASCADE ve görünümü yeniden adlandırmayı desteklemez. Görünüm önce sınanır, sonra silinip
      yeniden kurulur. -#}

{#- Tablo silme: lab kataloğu DROP ... CASCADE desteklemez. -#}
{% macro duckdb__drop_relation(relation) -%}
  {% call statement('drop_relation', auto_begin=False) -%}
    drop {{ relation.type }} if exists {{ relation }}
  {%- endcall %}
{% endmacro %}

{#- Önceki bir çalıştırmanın yarıda bıraktığı geçici tablolar silinir. -#}
{% macro lab_gecicileri_sil(hedef) %}
  {% set sorgu %}
    select table_name from system.information_schema.tables
    where table_catalog = '{{ hedef.database }}' and table_schema = '{{ hedef.schema }}'
      and table_type = 'BASE TABLE' and starts_with(table_name, '{{ hedef.identifier }}__dbt_tmp')
  {% endset %}
  {% for satir in run_query(sorgu) %}
    {% do adapter.drop_relation(api.Relation.create(database=hedef.database, schema=hedef.schema,
                                                    identifier=satir[0], type='table')) %}
  {% endfor %}
{% endmacro %}

{#- Tablo geçici adla kurulur; kurulum başarılı olursa eski tablo silinir ve yeni tablo hedefin adını alır. -#}
{% macro lab_tabloyu_kur(hedef, mevcut, sql) %}
  {% do lab_gecicileri_sil(hedef) %}
  {%- set yeni = hedef.incorporate(path={'identifier': hedef.identifier ~ '__dbt_tmp_' ~ run_started_at.strftime('%Y%m%d%H%M%S')}) -%}
  {% call statement('main') -%}
    {{ create_table_as(False, yeni, sql, partitioned_by=config.get('partitioned_by')) }}
  {%- endcall %}
  {% if mevcut is not none %}
    {% do adapter.drop_relation(mevcut) %}
  {% endif %}
  {% do adapter.rename_relation(yeni, hedef) %}
{% endmacro %}

{#- view modeli: SQL boş bir sonuçla sınanır; sorgu hatalıysa eski görünüm yerinde kalır. -#}
{% materialization view, adapter='duckdb' %}
  {%- set hedef = this.incorporate(type='view') -%}
  {%- set mevcut = load_cached_relation(this) -%}
  {{ run_hooks(pre_hooks) }}
  {% do run_query(get_empty_subquery_sql(sql)) %}
  {% if mevcut is not none %}
    {% do adapter.drop_relation(mevcut) %}
  {% endif %}
  {% call statement('main') -%}
    {{ get_create_view_as_sql(hedef, sql) }}
  {%- endcall %}
  {{ run_hooks(post_hooks) }}
  {% do adapter.commit() %}
  {{ return({'relations': [hedef]}) }}
{% endmaterialization %}

{#- table modeli: her çalıştırmada tablo baştan kurulur. -#}
{% materialization table, adapter='duckdb' %}
  {%- set hedef = this.incorporate(type='table') -%}
  {{ run_hooks(pre_hooks) }}
  {% do lab_tabloyu_kur(hedef, load_cached_relation(this), sql) %}
  {{ run_hooks(post_hooks) }}
  {% do adapter.commit() %}
  {{ return({'relations': [hedef]}) }}
{% endmaterialization %}

{#- incremental model: tablo yoksa ya da --full-refresh verildiyse tablo baştan kurulur. Tablo varsa modelin seçtiği
    satırlar geçici bir tabloya yazılır ve modelin stratejisiyle (merge, append, delete+insert) tabloya işlenir. -#}
{% materialization incremental, adapter='duckdb' %}
  {%- set hedef = this.incorporate(type='table') -%}
  {%- set mevcut = load_cached_relation(this) -%}
  {{ run_hooks(pre_hooks) }}
  {% if mevcut is none or should_full_refresh() or mevcut.is_view %}
    {% do lab_tabloyu_kur(hedef, mevcut, sql) %}
  {% else %}
    {% set gecici = make_temp_relation(hedef) %}
    {% do run_query(create_table_as(True, gecici, sql)) %}
    {% set strateji = adapter.get_incremental_strategy_macro(context, config.get('incremental_strategy') or 'default') %}
    {% call statement('main') -%}
      {{ strateji({'target_relation': hedef, 'temp_relation': gecici, 'unique_key': config.get('unique_key'),
                   'dest_columns': adapter.get_columns_in_relation(mevcut),
                   'incremental_predicates': config.get('incremental_predicates')}) }}
    {%- endcall %}
  {% endif %}
  {{ run_hooks(post_hooks) }}
  {% do adapter.commit() %}
  {{ return({'relations': [hedef]}) }}
{% endmaterialization %}
