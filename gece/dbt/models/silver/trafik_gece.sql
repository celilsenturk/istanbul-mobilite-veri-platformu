-- Köprü hücrelerinin silver tablosu: her ölçüm (DATE_TIME ve GEOHASH) tek satır, en son çekimdeki haliyle.
-- API bir günün son üç saatini ertesi gece tamamlanmış haliyle yeniden gönderir; aynı ölçüm bronze'da iki gecede
-- bulunabilir. Son çekim kazanır. Değerler metinden sayıya çevrilir.
-- Model her çalıştığında tabloyu bronze'un bütününden baştan kurar: hangi gece çalışırsa çalışsın sonuç aynıdır.
select DATE_TIME::timestamp          as DATE_TIME,
       GEOHASH,
       LATITUDE::double              as LATITUDE,
       LONGITUDE::double             as LONGITUDE,
       MINIMUM_SPEED::bigint         as MINIMUM_SPEED,
       MAXIMUM_SPEED::bigint         as MAXIMUM_SPEED,
       AVERAGE_SPEED::bigint         as AVERAGE_SPEED,
       NUMBER_OF_VEHICLES::bigint    as NUMBER_OF_VEHICLES,
       _gece                         as _cekim_gecesi
from {{ source('bronze', 'trafik_gece') }}
qualify row_number() over (partition by DATE_TIME, GEOHASH order by _gece desc) = 1
