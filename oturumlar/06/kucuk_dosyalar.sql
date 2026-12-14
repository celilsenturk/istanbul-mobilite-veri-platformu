-- Oturum 6 | Eğitmenin gösterimi: her gece eklenen küçük dosyalar ve tablonun bakımı
-- Spark SQL terminalinde: source oturumlar/06/kucuk_dosyalar.sql;
-- Önce gold tablosu kurulmuş olmalı: source spark/kopru_saatlik.sql;

-- 1. Aralık'ın ilk günüyle yeni bir tablo kurulur; sonraki altı gün, her gece bir INSERT ile eklenir.
DROP TABLE IF EXISTS lake.gold.gece_ekleme PURGE;
CREATE TABLE lake.gold.gece_ekleme USING iceberg AS
SELECT * FROM lake.gold.kopru_saatlik WHERE tarih = DATE '2024-12-01';
INSERT INTO lake.gold.gece_ekleme SELECT * FROM lake.gold.kopru_saatlik WHERE tarih = DATE '2024-12-02';
INSERT INTO lake.gold.gece_ekleme SELECT * FROM lake.gold.kopru_saatlik WHERE tarih = DATE '2024-12-03';
INSERT INTO lake.gold.gece_ekleme SELECT * FROM lake.gold.kopru_saatlik WHERE tarih = DATE '2024-12-04';
INSERT INTO lake.gold.gece_ekleme SELECT * FROM lake.gold.kopru_saatlik WHERE tarih = DATE '2024-12-05';
INSERT INTO lake.gold.gece_ekleme SELECT * FROM lake.gold.kopru_saatlik WHERE tarih = DATE '2024-12-06';
INSERT INTO lake.gold.gece_ekleme SELECT * FROM lake.gold.kopru_saatlik WHERE tarih = DATE '2024-12-07';

-- 2. Yedi gecenin izi: her yazma bir dosya ve bir snapshot bıraktı.
SELECT count(*) AS dosya, round(avg(file_size_in_bytes) / 1024, 1) AS ort_kb FROM lake.gold.gece_ekleme.files;
SELECT count(*) AS snapshot FROM lake.gold.gece_ekleme.snapshots;

-- 3. Compaction: küçük dosyalar tek dosyada birleşir. Compaction da bir yazmadır ve yeni bir snapshot bırakır;
--    eski dosyalar eski snapshot'lar için diskte kalır.
CALL lake.system.rewrite_data_files(table => 'gold.gece_ekleme');
SELECT count(*) AS dosya, round(avg(file_size_in_bytes) / 1024, 1) AS ort_kb FROM lake.gold.gece_ekleme.files;
SELECT count(*) AS snapshot FROM lake.gold.gece_ekleme.snapshots;

-- 4. Eski snapshot'ların silinmesi: son snapshot kalır, artık kimsenin okumadığı dosyalar diskten silinir.
CALL lake.system.expire_snapshots(table => 'gold.gece_ekleme', older_than => current_timestamp(), retain_last => 1);
SELECT count(*) AS snapshot FROM lake.gold.gece_ekleme.snapshots;

-- 5. Gösterimin tablosu silinir.
DROP TABLE lake.gold.gece_ekleme PURGE;
