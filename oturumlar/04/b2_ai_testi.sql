.pager off
-- Oturum 4 | Blok 2: AI'ın görünümünü sınamak
-- Ön koşul: Uygulama 2 çalıştı; trafik_api görünümü tam. AI'ın görünümü oturumlar/04/ai_gorunum.sql dosyasında.
-- DuckDB'de çalışır: .read oturumlar/04/b2_ai_testi.sql

.read oturumlar/04/ai_gorunum.sql

-- Test 1: kolonlar ve tipler
DESCRIBE trafik_api_ai;

-- Test 2: çekim başına kayıt sayısı. İki görünüm aynı sayıları vermeli.
SELECT 'trafik_api_ai' AS gorunum, _cekim_zamani, count(*) AS kayit
FROM trafik_api_ai
GROUP BY ALL
UNION ALL
SELECT 'trafik_api', _cekim_zamani, count(*)
FROM trafik_api
GROUP BY ALL
ORDER BY _cekim_zamani, gorunum;

-- Test 3: satırlar birebir aynı mı? İki sayı da 0 olmalı.
SELECT (SELECT count(*) FROM (
            SELECT DATE_TIME, GEOHASH, LATITUDE, LONGITUDE, MINIMUM_SPEED, MAXIMUM_SPEED, AVERAGE_SPEED,
                   NUMBER_OF_VEHICLES, _kaynak_dosya, _cekim_zamani FROM trafik_api_ai
            EXCEPT
            SELECT DATE_TIME, GEOHASH, LATITUDE, LONGITUDE, MINIMUM_SPEED, MAXIMUM_SPEED, AVERAGE_SPEED,
                   NUMBER_OF_VEHICLES, _kaynak_dosya, _cekim_zamani FROM trafik_api)) AS yalniz_ai,
       (SELECT count(*) FROM (
            SELECT DATE_TIME, GEOHASH, LATITUDE, LONGITUDE, MINIMUM_SPEED, MAXIMUM_SPEED, AVERAGE_SPEED,
                   NUMBER_OF_VEHICLES, _kaynak_dosya, _cekim_zamani FROM trafik_api
            EXCEPT
            SELECT DATE_TIME, GEOHASH, LATITUDE, LONGITUDE, MINIMUM_SPEED, MAXIMUM_SPEED, AVERAGE_SPEED,
                   NUMBER_OF_VEHICLES, _kaynak_dosya, _cekim_zamani FROM trafik_api_ai)) AS yalniz_bizim;
