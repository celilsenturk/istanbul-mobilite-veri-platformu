# Trafik API'sinin Kayıtlı Yanıtları

Bu klasördeki JSON dosyaları, Saatlik Trafik Yoğunluk Veri Seti'nin köprü hücrelerine ait 5-11 Şubat 2024 kayıtlarını taşır. Hücreler Oturum 6'daki 26 hücredir (`oturumlar/09/kopru_hucre.csv`). Dosyalar lab için `trafik_2024_02.csv.gz` dosyasından üretildi. Biçimleri Oturum 4'teki gibi CKAN'ın `datastore_search` yanıtıdır: kayıtlar `result.records` dizisinde durur, `_id` dışındaki değerler metin olarak gelir. `result.total` gecenin toplam kayıt sayısını, `result.limit` sayfa sınırını verir: bir sayfada en çok 200 kayıt bulunur.

Her gece bir yanıttır. Gecenin yanıtı önceki günün ölçümlerini ve ondan önceki günün son üç saatini (21:00-23:00) taşır. Bir günün ilk çekiminde son üç saatin bazı ölçümleri henüz yoktur, bazılarının araç sayısı eksiktir; ertesi gecenin yanıtı bu üç saati kaynağın tamamladığı haliyle yeniden verir. Bir ölçümü `DATE_TIME` ve `GEOHASH` birlikte tanımlar.

| Gece | Ölçümler | Kayıt | Sayfa |
|---|---|---|---|
| 2024-02-06 | 5 Şubat | 589 | 3 |
| 2024-02-07 | 6 Şubat ve 5 Şubat'ın son üç saati | 673 | 4 |
| 2024-02-08 | 7 Şubat ve 6 Şubat'ın son üç saati | 672 | 4 |
| 2024-02-09 | 8 Şubat ve 7 Şubat'ın son üç saati | 674 | 4 |
| 2024-02-10 | 9 Şubat ve 8 Şubat'ın son üç saati | 678 | 4 |
| 2024-02-11 | 10 Şubat ve 9 Şubat'ın son üç saati | 670 | 4 |
| 2024-02-12 | 11 Şubat ve 10 Şubat'ın son üç saati | 676 | 4 |

Dosya adı gecenin tarihini ve sayfa numarasını verir: `2024-02-09_sayfa3.json`.

Kayıtlı yanıtlar iki gecenin aksaklığını taşır. `gece/indir.sh` bu aksaklıkları görevin deneme numarasına göre canlandırır:

- 9 Şubat gecesi API 3. sayfa için ilk istekte 503 Service Unavailable döndürür; ikinci istekte sayfa iner.
- 12 Şubat gecesi API 4. sayfa için ilk üç istekte 503 döndürür; dördüncü istekte sayfa iner.

Kaynak: İBB Açık Veri Portalı (data.ibb.gov.tr), İBB Açık Veri Lisansı. Geç tamamlanan saatler ve API'nin aksaklıkları lab kopyasında eğitim için canlandırılmıştır.
