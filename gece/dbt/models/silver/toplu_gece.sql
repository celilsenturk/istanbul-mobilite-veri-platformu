-- Toplu ulaşımın silver tablosu: her gün, saat, ulaşım türü ve hat tek satır, en son gecenin dosyasındaki haliyle.
-- Model her çalıştığında tabloyu bronze'un bütününden baştan kurar: hangi gece çalışırsa çalışsın sonuç aynıdır.
select transition_date,
       transition_hour,
       road_type,
       line_name,
       number_of_passage,
       number_of_passenger,
       _gece as _yukleme_gecesi
from {{ source('bronze', 'toplu_gece') }}
qualify row_number() over (partition by transition_date, transition_hour, road_type, line_name
                           order by _gece desc) = 1
