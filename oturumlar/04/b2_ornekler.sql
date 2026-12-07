.pager off
-- Oturum 4 | Blok 2 örnekleri: API yanıtları ve JSON
-- DuckDB'de çalışır: .read oturumlar/04/b2_ornekler.sql
-- veri/api/trafik_1_subat klasöründeki üç dosya, trafik API'sinin 1 Şubat 2024 için kayıtlı yanıtlarıdır.
-- Dosya adının ilk 16 karakteri yanıtın çekildiği zamanı verir.

-- Örnek 1: her dosya bir yanıt. Toplam kayıt, sayfa sınırı, sayfadaki kayıt ve sonraki sayfanın adresi.
SELECT parse_filename(filename) AS dosya,
       result.total AS toplam,
       result.limit AS sinir,
       len(result.records) AS kayit,
       result._links.next AS sonraki
FROM read_json('veri/api/trafik_1_subat/*.json', filename = true)
ORDER BY dosya;

-- Örnek 2: unnest listeyi satırlara açar. İlk dosyanın ilk üç kaydı.
SELECT unnest(result.records, recursive := true)
FROM read_json('veri/api/trafik_1_subat/2024-02-02T01-10_sayfa1.json')
LIMIT 3;

-- Örnek 3: kolonların tipi. Tırnak içinde gelen sayılar metin (VARCHAR) olarak kalır.
DESCRIBE
SELECT unnest(result.records, recursive := true)
FROM read_json('veri/api/trafik_1_subat/2024-02-02T01-10_sayfa1.json');

-- Örnek 4: metin olarak en büyük değer ile sayı olarak en büyük değer
SELECT max(r.NUMBER_OF_VEHICLES) AS metin_en_buyuk,
       max(r.NUMBER_OF_VEHICLES::BIGINT) AS sayi_en_buyuk
FROM (SELECT unnest(result.records) AS r
      FROM read_json('veri/api/trafik_1_subat/*.json'));

-- Örnek 5: aynı ölçüm iki çekimde. 1 Şubat 21:00'deki sxkc0u hücresi.
SELECT parse_filename(filename) AS dosya,
       r._id, r.DATE_TIME, r.GEOHASH, r.NUMBER_OF_VEHICLES
FROM (SELECT unnest(result.records) AS r, filename
      FROM read_json('veri/api/trafik_1_subat/*.json', filename = true))
WHERE r.GEOHASH = 'sxkc0u' AND r.DATE_TIME = TIMESTAMP '2024-02-01 21:00:00'
ORDER BY dosya;
