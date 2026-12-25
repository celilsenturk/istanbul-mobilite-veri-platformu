-- Gece zinciri | kalite: bronze'a yazılan satır sayısı API'nin bildirdiği toplamla aynı mı?
-- Çalıştıran: bash gece/duckdb.sh gece/kalite.sql 2024-02-06
-- API her sayfada gecenin toplam kayıt sayısını (total) da verir. Bronze'daki satır sayısı bu toplamı tutmazsa
-- error() sorguyu hatayla bitirir; görev başarısız olur ve zincir durur. Silver ve köprü raporu eksik veriyle kurulmaz.
SELECT CASE
         WHEN b.satir = a.toplam
           THEN printf('kalite: %s gecesi, API %d kayıt bildirdi, bronze''da %d satır var. TAMAM',
                       getvariable('gece'), a.toplam, b.satir)
         ELSE error(printf('kalite: %s gecesi, API %d kayıt bildirdi, bronze''da %d satır var. Eksik veriyle devam edilmez.',
                           getvariable('gece'), a.toplam, b.satir))
       END
FROM (SELECT max(result.total) AS toplam
      FROM read_json('veri/trafik_gece/' || getvariable('gece') || '_sayfa*.json')) a,
     (SELECT count(*) AS satir
      FROM lake.bronze.trafik_gece
      WHERE _gece = getvariable('gece')::DATE) b;
