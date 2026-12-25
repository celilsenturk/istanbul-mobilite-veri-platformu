-- Ödev zinciri | kalite: bronze'daki satırlar portalın listesini tutuyor mu?
-- Çalıştıran: bash gece/duckdb.sh gece/toplu_kalite.sql 2024-02-06
-- Portal her gece bir liste yayımlar: gecenin dosyaları ve her dosyanın satır sayısı. Bronze'daki dosya ve satır
-- sayısı listeyi tutmazsa error() sorguyu hatayla bitirir; görev başarısız olur ve silver kurulmaz.
SELECT CASE
         WHEN b.dosya = l.dosya AND b.satir = l.satir
           THEN printf('kalite: %s gecesi, liste %d dosya ve %d satır bildirdi, bronze''da %d dosya ve %d satır var. TAMAM',
                       getvariable('gece'), l.dosya, l.satir, b.dosya, b.satir)
         ELSE error(printf('kalite: %s gecesi, liste %d dosya ve %d satır bildirdi, bronze''da %d dosya ve %d satır var. Eksik veriyle devam edilmez.',
                           getvariable('gece'), l.dosya, l.satir, b.dosya, b.satir))
       END
FROM (SELECT count(*) AS dosya, sum(d.satir) AS satir
      FROM (SELECT unnest(dosyalar) AS d
            FROM read_json('oturumlar/09/toplu/' || getvariable('gece') || '_liste.json'))) l,
     (SELECT count(DISTINCT _dosya) AS dosya, count(*) AS satir
      FROM lake.bronze.toplu_gece
      WHERE _gece = getvariable('gece')::DATE) b;
