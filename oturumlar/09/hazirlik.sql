-- Oturum 9 | Hazırlık: köprü hücreleri tablosu. hazirlik.sh çalıştırır.
-- lake.silver.kopru_hucre Oturum 6'da kurulmuştu: beş köprünün çevresindeki 26 trafik hücresi. Tablo yoksa ya da
-- 26 satır değilse oturumlar/09/kopru_hucre.csv dosyasından kurulur; doğruysa dokunulmaz.
CREATE TABLE IF NOT EXISTS lake.silver.kopru_hucre AS
SELECT * FROM read_csv('oturumlar/09/kopru_hucre.csv');
BEGIN TRANSACTION;
DELETE FROM lake.silver.kopru_hucre
WHERE (SELECT count(*) FROM lake.silver.kopru_hucre) <> 26;
INSERT INTO lake.silver.kopru_hucre
SELECT * FROM read_csv('oturumlar/09/kopru_hucre.csv')
WHERE NOT EXISTS (SELECT 1 FROM lake.silver.kopru_hucre);
COMMIT;
SELECT CASE WHEN (SELECT count(*) FROM lake.silver.kopru_hucre) = 26
             AND (SELECT count(DISTINCT kopru) FROM lake.silver.kopru_hucre) = 5
            THEN 'TAMAM' ELSE 'EKSİK' END;
