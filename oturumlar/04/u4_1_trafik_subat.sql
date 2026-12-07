.pager off
-- Oturum 4 | Uygulama 1: Şubat trafik dosyasını tekrar çalıştırılabilir yüklemek
-- 1. ① ve ② numaralı yorumların altına birer ifade yazın. Kalıp Blok 1 örneklerinin 4. örneğinde.
-- 2. Dosyayı kaydedin: Ctrl+S
-- 3. DuckDB'de iki kez çalıştırın: .read oturumlar/04/u4_1_trafik_subat.sql
-- Sonuç trafik bronze tablosundaki dosyaları, satır ve yükleme sayılarıyla gösterir. İkinci çalıştırmadan sonra Şubat
-- satırını sohbete yazın.
-- Bir ifade hata verirse dosyanın kalanı çalışmaz ve işlem açık kalır. DuckDB'de önce ROLLBACK; yazın, sonra ifadeyi
-- düzeltip dosyayı yeniden çalıştırın.

BEGIN;

-- ① Eski Şubat satırlarını silin.
--   lake.bronze.trafik tablosunda _kaynak_dosya değeri 'trafik_2024_02.csv.gz' olan satırlar: DELETE FROM ... WHERE ...

-- ② Şubat dosyasını yükleyin.
--   Kalıp Blok 1 örneklerinin 4. örneğinde: INSERT INTO ... SELECT ... FROM read_csv('veri/trafik_2024_02.csv.gz', ...)

COMMIT;

-- Kontrol 1: dosya başına satır ve yükleme sayısı
SELECT _kaynak_dosya, count(*) AS satir, count(DISTINCT _yukleme_zamani) AS yukleme
FROM lake.bronze.trafik
GROUP BY ALL
ORDER BY _kaynak_dosya;

-- Kontrol 2: kaynak dosyadaki satır sayısı. Tablodaki Şubat satırlarıyla aynı olmalı.
SELECT count(*) AS kaynak_subat FROM read_csv('veri/trafik_2024_02.csv.gz');

-- İleri görev: Mart dosyası (trafik_2024_03.csv.gz) için aynı işlem. /* ve */ satırlarını silin, ③ ve ④'ün altına
-- ifadeleri yazın. Tablodaki Mart satırları kaynak dosyadaki satır sayısıyla karşılaştırılır.
/*
BEGIN;

-- ③ Eski Mart satırlarını silin.

-- ④ Mart dosyasını yükleyin.

COMMIT;
*/
