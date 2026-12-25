# Ödev | Portalın Kayıtlı Dosyaları

Bu klasördeki dosyalar, Saatlik Toplu Ulaşım Veri Seti'nin 5-11 Şubat 2024 kayıtlarını hat ve saat düzeyinde taşır. Dosyalar lab için `toplu_ulasim_2024_02.csv.gz` dosyasından üretildi: aynı gün, saat, ulaşım türü ve hattın satırları toplandı. Kolonlar: `transition_date`, `transition_hour`, `road_type`, `line_name`, `number_of_passage` (yolculuk), `number_of_passenger` (yolcu).

Portal her gece önceki günün dosyalarını yayımlar: her ulaşım türü için bir dosya (`rayli`, `karayolu`, `deniz`) ve gecenin listesi. Liste (`2024-02-06_liste.json`) gecenin dosyalarını ve her dosyanın satır sayısını verir.

| Gece | Ölçüm günü | rayli | karayolu | deniz |
|---|---|---|---|---|
| 2024-02-06 | 5 Şubat | 402 | 12.783 | 678 |
| 2024-02-07 | 6 Şubat | 390 | 12.769 | 670 |
| 2024-02-08 | 7 Şubat | 398 | 12.866 | 681 |
| 2024-02-09 | 8 Şubat | 399 | 12.901 | 679 |
| 2024-02-10 | 9 Şubat | 405 | 12.891 | 681 |
| 2024-02-11 | 10 Şubat | 423 | 11.420 | 684 |
| 2024-02-12 | 11 Şubat | 419 | 9.908 | 640 |

Kayıtlı dosyalar bir gecenin aksaklığını taşır: 10 Şubat gecesi portal karayolu dosyası için ilk istekte 504 Gateway Timeout döndürür; ikinci istekte dosya iner. `gece/toplu_indir.sh` bu aksaklığı görevin deneme numarasına göre canlandırır.

Kaynak: İBB Açık Veri Portalı (data.ibb.gov.tr), İBB Açık Veri Lisansı.
