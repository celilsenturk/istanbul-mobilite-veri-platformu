-- Köprü bakım ekibinin gold tablosu: her köprü, gün ve saat için o saatin trafiği.
-- Spark SQL terminalinde:  source spark/kopru_saatlik.sql;
-- Terminalde:              bash oturumlar/06/spark.sh -f spark/kopru_saatlik.sql
-- CREATE OR REPLACE: dosya ikinci kez çalıştığında tablo yeniden yazılır, satırlar ikiye katlanmaz.
CREATE OR REPLACE TABLE lake.gold.kopru_saatlik
USING iceberg
AS
SELECT k.kopru,
       to_date(t.DATE_TIME)                AS tarih,
       hour(t.DATE_TIME)                   AS saat,
       round(avg(t.NUMBER_OF_VEHICLES), 1) AS ort_arac,
       round(avg(t.AVERAGE_SPEED), 1)      AS ort_hiz,
       count(*)                            AS olcum
FROM lake.bronze.trafik t
JOIN lake.silver.kopru_hucre k ON t.GEOHASH = k.geohash
GROUP BY k.kopru, tarih, saat;

SELECT count(*) AS satir, count(DISTINCT kopru) AS kopru, min(tarih) AS ilk_gun, max(tarih) AS son_gun
FROM lake.gold.kopru_saatlik;
