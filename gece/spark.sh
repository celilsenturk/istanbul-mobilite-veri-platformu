#!/bin/bash
# Gece zinciri | Spark SQL adımı. Depo kökünde çalışır: bash gece/spark.sh -f gece/kopru.sql
# Spark'ın ayarları .lab/spark/spark-defaults.conf dosyasından gelir: local[2] (iki çekirdek), sürücü belleği 1 GB,
# lake kataloğu (Polaris). Dosya gizli anahtar taşır, ekranda açılmaz. spark-sql üç ayarla açılır:
#   spark.log.level=ERROR                      Spark'ın bilgi ve uyarı satırlarını gizler; hatalar görünür.
#   spark.sql.catalogImplementation=in-memory  Spark'ın kendi yerel kataloğunu kurmaz; tablolarımız lake kataloğunda.
#   hive.cli.print.header=true                 Sonucun üstüne kolon adlarını yazar.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
bash lab/servis.sh baslat > /dev/null || { echo "HATA: lab servisleri başlamadı."; exit 1; }
export SPARK_CONF_DIR="${PWD}/.lab/spark"
export PATH="/opt/lab/venv/bin:${PATH}"
exec spark-sql --conf spark.log.level=ERROR \
               --conf spark.sql.catalogImplementation=in-memory \
               --hiveconf hive.cli.print.header=true "$@"
