-- Gece zinciri | bronze: gecenin API sayfalarındaki kayıtlar lake.bronze.trafik_gece tablosuna yazılır.
-- Çalıştıran: bash gece/duckdb.sh gece/bronze.sql 2024-02-06. Gecenin tarihi getvariable('gece') ile okunur.
-- Kayıtlar API'den geldiği gibi, metin olarak durur. Her satıra gecenin tarihi (_gece) ve sayfa dosyası (_dosya) eklenir.
-- Aynı gece ikinci kez yüklenirse önce o gecenin satırları silinir, sonra yeniden yazılır: satırlar ikiye katlanmaz.
CREATE TABLE IF NOT EXISTS lake.bronze.trafik_gece (
    _gece              DATE,
    _dosya             VARCHAR,
    _id                BIGINT,
    DATE_TIME          VARCHAR,
    LATITUDE           VARCHAR,
    LONGITUDE          VARCHAR,
    GEOHASH            VARCHAR,
    MINIMUM_SPEED      VARCHAR,
    MAXIMUM_SPEED      VARCHAR,
    AVERAGE_SPEED      VARCHAR,
    NUMBER_OF_VEHICLES VARCHAR
);

-- Gecenin sayfaları: veri/trafik_gece/2024-02-06_sayfa1.json, sayfa2.json ...
CREATE TEMP TABLE gelen AS
SELECT getvariable('gece')::DATE AS _gece,
       parse_filename(filename)  AS _dosya,
       r.*
FROM (SELECT unnest(result.records) AS r, filename
      FROM read_json('veri/trafik_gece/' || getvariable('gece') || '_sayfa*.json', filename = true));

SET VARIABLE silinen = (SELECT count(*) FROM lake.bronze.trafik_gece WHERE _gece = getvariable('gece')::DATE);

BEGIN TRANSACTION;
DELETE FROM lake.bronze.trafik_gece WHERE _gece = getvariable('gece')::DATE;
INSERT INTO lake.bronze.trafik_gece
SELECT _gece, _dosya, _id, DATE_TIME, LATITUDE, LONGITUDE, GEOHASH,
       MINIMUM_SPEED, MAXIMUM_SPEED, AVERAGE_SPEED, NUMBER_OF_VEHICLES
FROM gelen;
COMMIT;

SELECT printf('bronze: %s gecesi, önce silinen %d satır, yazılan %d satır; tabloda %d gece, %d satır',
              getvariable('gece'), getvariable('silinen'),
              (SELECT count(*) FROM lake.bronze.trafik_gece WHERE _gece = getvariable('gece')::DATE),
              (SELECT count(DISTINCT _gece) FROM lake.bronze.trafik_gece),
              (SELECT count(*) FROM lake.bronze.trafik_gece));
