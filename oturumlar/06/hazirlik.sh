#!/bin/bash
# Oturum 6 | Hazırlık. Depo kökünde çalışır: bash oturumlar/06/hazirlik.sh
# 1. Lab servislerinin çalıştığını sınar.
# 2. Trafik bronze tablosunu 12 aya tamamlar: her aylık dosya tabloda tam bir kez bulunur. Eksik aylar dosyalardan
#    eklenir; tablo doğruysa hiçbir şey değişmez.
# 3. Köprü hücreleri tablosunu kurar: lake.silver.kopru_hucre (26 satır).
# 4. Spark'ın kataloğa bağlandığını, köprü hücrelerini okuyarak sınar.
set -uo pipefail
cd "$(dirname "$0")/../.." || exit 1

if [ ! -f .lab/ortam.env ] || [ ! -f oturumlar/06/kopru_hucre.csv ]; then
    echo "EKSİK: dosya depo kökünde çalışır ve önce make oturum N=06 gerekir. Bu satırı sohbete kopyalayın."
    exit 1
fi
for ay in 01 02 03 04 05 06 07 08 09 10 11 12; do
    if [ ! -f "veri/trafik_2024_${ay}.csv.gz" ]; then
        echo "EKSİK: veri/trafik_2024_${ay}.csv.gz yok. Terminalde make veri çalıştırın, sonra hazırlığı tekrarlayın."
        exit 1
    fi
done

echo "1/3 Lab servisleri"
make -s baslat > /dev/null || { echo "EKSİK: lab servisleri başlamadı. Bu satırı sohbete kopyalayın."; exit 1; }

echo "2/3 Trafik bronze tablosu ve köprü hücreleri (eksik aylar eklenirse bir iki dakika sürer)"
DURUM=$(duckdb -no-agent -init .lab/baglan.sql :memory: -csv -noheader -c ".read oturumlar/06/hazirlik.sql" 2>&1 | tail -1)
if [ "$DURUM" != "TAMAM" ]; then
    echo "EKSİK: tablolar beklenenden farklı ($DURUM). Bu satırı sohbete kopyalayın."
    exit 1
fi

echo "3/3 Spark bağlantısı (Spark'ın açılması yarım dakika kadar sürer)"
SPARK_CIKTISI="$(bash oturumlar/06/spark.sh -e "SELECT count(*) AS hucre FROM lake.silver.kopru_hucre;" 2>&1)"
if ! grep -qx "26" <<< "${SPARK_CIKTISI}"; then
    echo "EKSİK: Spark kataloğa bağlanamadı. Aşağıdaki son satırları sohbete kopyalayın."
    tail -5 <<< "${SPARK_CIKTISI}"
    exit 1
fi

echo "HAZIR: trafik bronze tablosu 12 ay 19.080.773 satır, köprü hücreleri 26 satır, Spark kataloğa bağlı"
