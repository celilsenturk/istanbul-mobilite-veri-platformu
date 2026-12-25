-- Gece zinciri | köprü raporu (gold): her köprünün her gün ve saatteki trafiği, silver'ın son halinden.
-- Çalıştıran: bash gece/spark.sh -f gece/kopru.sql
-- Tablo her çalıştırmada silver'ın bütününden baştan yazılır (CREATE OR REPLACE): rapor hangi gece kurulursa
-- kurulsun silver'daki en son değerleri taşır.
CREATE OR REPLACE TABLE lake.gold.kopru_rapor
USING iceberg
AS
SELECT k.kopru,
       to_date(t.DATE_TIME)                AS tarih,
       hour(t.DATE_TIME)                   AS saat,
       round(avg(t.NUMBER_OF_VEHICLES), 1) AS ort_arac,
       round(avg(t.AVERAGE_SPEED), 1)      AS ort_hiz,
       count(*)                            AS olcum
FROM lake.silver.trafik_gece t
JOIN lake.silver.kopru_hucre k ON t.GEOHASH = k.geohash
GROUP BY k.kopru, tarih, saat;

-- Köprü bakım ekibinin sabah okuduğu özet: raporun son gününde her köprünün en yoğun saati.
SELECT kopru, tarih, saat AS en_yogun_saat, ort_arac, ort_hiz
FROM (SELECT *, row_number() OVER (PARTITION BY kopru ORDER BY ort_arac DESC, saat) AS sira
      FROM lake.gold.kopru_rapor
      WHERE tarih = (SELECT max(tarih) FROM lake.gold.kopru_rapor))
WHERE sira = 1
ORDER BY ort_arac DESC;
