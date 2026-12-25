-- Ödev zinciri | bronze: gecenin toplu ulaşım dosyaları lake.bronze.toplu_gece tablosuna yazılır.
-- Çalıştıran: bash gece/duckdb.sh gece/toplu_bronze.sql 2024-02-06
-- Her satıra gecenin tarihi (_gece) ve dosyanın adı (_dosya) eklenir. Aynı gece ikinci kez yüklenirse önce o gecenin
-- satırları silinir, sonra yeniden yazılır: satırlar ikiye katlanmaz.
CREATE TABLE IF NOT EXISTS lake.bronze.toplu_gece (
    _gece               DATE,
    _dosya              VARCHAR,
    transition_date     DATE,
    transition_hour     INTEGER,
    road_type           VARCHAR,
    line_name           VARCHAR,
    number_of_passage   BIGINT,
    number_of_passenger BIGINT
);

CREATE TEMP TABLE gelen AS
SELECT getvariable('gece')::DATE AS _gece, parse_filename(filename) AS _dosya, * EXCLUDE (filename)
FROM read_csv('veri/toplu_gece/' || getvariable('gece') || '_*.csv.gz', filename = true,
              columns = {'transition_date': 'DATE', 'transition_hour': 'INTEGER', 'road_type': 'VARCHAR',
                         'line_name': 'VARCHAR', 'number_of_passage': 'BIGINT', 'number_of_passenger': 'BIGINT'});

SET VARIABLE silinen = (SELECT count(*) FROM lake.bronze.toplu_gece WHERE _gece = getvariable('gece')::DATE);

BEGIN TRANSACTION;
DELETE FROM lake.bronze.toplu_gece WHERE _gece = getvariable('gece')::DATE;
INSERT INTO lake.bronze.toplu_gece
SELECT _gece, _dosya, transition_date, transition_hour, road_type, line_name, number_of_passage, number_of_passenger
FROM gelen;
COMMIT;

SELECT printf('bronze: %s gecesi, önce silinen %d satır, yazılan %d satır (%d dosya); tabloda %d gece, %d satır',
              getvariable('gece'), getvariable('silinen'),
              (SELECT count(*) FROM lake.bronze.toplu_gece WHERE _gece = getvariable('gece')::DATE),
              (SELECT count(DISTINCT _dosya) FROM lake.bronze.toplu_gece WHERE _gece = getvariable('gece')::DATE),
              (SELECT count(DISTINCT _gece) FROM lake.bronze.toplu_gece),
              (SELECT count(*) FROM lake.bronze.toplu_gece));
