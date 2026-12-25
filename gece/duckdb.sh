#!/bin/bash
# Gece zinciri | DuckDB adımı: bir SQL dosyasını, lab kataloğuna bağlı DuckDB'de gecenin tarihiyle çalıştırır.
# Kullanım: bash gece/duckdb.sh gece/bronze.sql 2024-02-06
# Katalog bağlantısı .lab/baglan.sql dosyasından gelir; dosya gizli anahtar taşır, ekranda açılmaz.
# SQL dosyası gecenin tarihini getvariable('gece') ile okur. Bir sorgu hata verirse DuckDB orada durur ve betik
# sıfırdan farklı bir kodla çıkar; Airflow görevi başarısız sayar.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
SQL="${1:-}"
GECE="${2:-}"
if [ ! -f "${SQL}" ] || ! [[ "${GECE}" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]]; then
    echo "HATA: kullanım bash gece/duckdb.sh <dosya.sql> <YYYY-AA-GG>. Gelen: '${SQL}' '${GECE}'"
    exit 1
fi
exec duckdb -no-agent -bail -noheader -list :memory: \
     -c ".output /dev/null" -c ".read .lab/baglan.sql" -c ".output" \
     -c "SET VARIABLE gece = '${GECE}';" -c ".read ${SQL}"
