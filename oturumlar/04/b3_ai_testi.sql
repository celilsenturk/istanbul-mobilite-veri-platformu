.pager off
-- Oturum 4 | Blok 3: AI'ın MERGE'ünü sınamak
-- Ön koşul: Blok 3 örnekleri ve Uygulama 3 çalıştı. AI'ın MERGE'ü oturumlar/04/ai_merge.sql dosyasında.
-- DuckDB'de çalışır: .read oturumlar/04/b3_ai_testi.sql
-- Dosya boş bir lake.silver.trafik_ai tablosu kurar, AI'ın MERGE'ünü iki kez çalıştırır ve her çalıştırmadan sonra
-- tabloyu Blok 3'ün kontrol makrosuyla ölçer. lake.silver.trafik tablosuna dokunulmaz.

-- Boş hedef tablo: lake.silver.trafik ile aynı kolonlar
DROP TABLE IF EXISTS lake.silver.trafik_ai;
CREATE TABLE lake.silver.trafik_ai AS
SELECT * FROM lake.silver.trafik LIMIT 0;

-- Test 1: ilk çalıştırma. satir ve anahtar aynı, eksik ve fazla 0 olmalı.
.read oturumlar/04/ai_merge.sql
FROM yukleme_kontrol('lake.silver.trafik_ai');

-- Test 2: ikinci çalıştırma. Satır ve snapshot sayısı değişmemeli.
.read oturumlar/04/ai_merge.sql
FROM yukleme_kontrol('lake.silver.trafik_ai');
