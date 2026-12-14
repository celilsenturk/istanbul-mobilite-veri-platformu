-- Oturum 6 | Ödev: bir hafta önceyle karşılaştırma
-- Bu dosyayı siz dolduruyorsunuz. Çalıştırma, terminalde depo kökünden:
--   bash oturumlar/06/spark.sh -f spark/kopru_haftalik.sql
-- Dosya kendi başına çalışır: ikinci kez çalıştığında aynı tabloyu verir.

-- Adım 1. lake.gold.kopru_haftalik tablosu
-- Kaynak: lake.gold.kopru_saatlik. Her köprü, gün ve saat için bir satır. Kolonlar:
--   kopru, tarih, saat, ort_arac  kaynak tablodaki gibi
--   gecen_hafta                   aynı köprüde, 7 gün önce, aynı saatteki ort_arac
--   fark                          ort_arac - gecen_hafta, bir ondalıkla
-- 7 gün önceki satırı olmayan satırlar tabloya girmez.
CREATE OR REPLACE TABLE lake.gold.kopru_haftalik
USING iceberg
AS
SELECT b.kopru,
       b.tarih,
       b.saat,
       b.ort_arac,
       g.ort_arac AS gecen_hafta,
       round(b.ort_arac - g.ort_arac, 1) AS fark
FROM lake.gold.kopru_saatlik b
JOIN lake.gold.kopru_saatlik g
  ON b.kopru = g.kopru
 AND b.saat = g.saat
 AND g.tarih = date_sub(b.tarih, 7);


-- Adım 2. Bakım ekibinin sorusu: gece 03.00'te trafiği haftadan haftaya en çok oynayan köprü
-- Her köprü için saat 3 satırlarında fark'ın mutlak değerinin ortalaması (abs), büyükten küçüğe.
SELECT kopru,
       round(avg(abs(fark)), 1) AS ort_oynama
FROM lake.gold.kopru_haftalik
WHERE saat = 3
GROUP BY kopru
ORDER BY ort_oynama DESC;


-- Performans notu. Her sorunun altındaki Cevap satırını doldurun; satırlar -- ile başlar.
-- 1. Spark Adım 1'deki join için hangi stratejiyi seçti? Planın hangi satırında gördünüz, neden bu stratejiyi seçti?
-- Cevap: Spark BroadcastHashJoin stratejisini seçti; EXPLAIN çıktısındaki Physical Plan altında
--   "+- BroadcastHashJoin [kopru, saat, date_sub(tarih, 7)], [kopru, saat, tarih], Inner, BuildRight" satırında görülüyor.
--   lake.gold.kopru_saatlik.files sorgusuna göre kaynak tablo tek dosyada yalnızca 208.8 KB boyutundadır; bu boyut
--   10 MB'lık varsayılan autoBroadcastJoinThreshold eşiğinin çok altında olduğu için Spark shuffle yerine tabloyu kopyalayarak birleştirdi.
-- 2. lake.gold.kopru_haftalik kaç dosyadan oluşuyor? Bu tabloya partition ekler miydiniz? Neden?
-- Cevap: lake.gold.kopru_haftalik.files sorgusuna göre tablo 1 dosyadan (261.2 KB) oluşuyor. Bu tabloya partition eklemezdim;
--   çünkü Uygulama 4'te görüldüğü gibi 37.226 satırlık (261.2 KB) küçük bir tabloyu tarihe göre bölmek yüzlerce çok küçük dosya
--   üreterek dosya açma maliyetini artırır ve yıl genelini okuyan sorguları yavaşlatır (partition yüzlerce MB'lık bölümlerde kazandırır).
-- 3. Adım 2'nin sonucuna göre bakım ekibi geçen haftanın gece trafiğine hangi köprüde en az güvenebilir?
-- Cevap: Yavuz Sultan Selim Köprüsü'nde en az güvenebilir; gece saat 03.00'te haftadan haftaya ortalama mutlak fark (ort_oynama)
--   13.1 araç ile beş köprü arasında açık ara en yüksek oynama bu köprüdedir (diğer köprüler 4.5 ile 7.2 araç arasındadır).
