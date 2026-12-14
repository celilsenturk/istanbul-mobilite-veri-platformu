#!/bin/bash
# Oturum 6 | Spark SQL terminali. Depo kökünde çalışır: bash oturumlar/06/spark.sh
# Spark'ın ayarları .lab/spark/spark-defaults.conf dosyasından gelir: local[2] (iki çekirdek), sürücü belleği 1 GB,
# lake kataloğu (Polaris). Bu betik lab servislerinin çalıştığını sınar ve spark-sql'i üç ayarla açar:
#   spark.log.level=ERROR                      Spark'ın bilgi ve uyarı satırlarını gizler; hatalar görünür.
#   spark.sql.catalogImplementation=in-memory  Spark'ın kendi yerel kataloğunu kurmaz; tablolarımız lake kataloğunda.
#   hive.cli.print.header=true                 Sonucun üstüne kolon adlarını yazar.
# Bir SQL dosyasını baştan sona çalıştırmak için: bash oturumlar/06/spark.sh -f spark/kopru_haftalik.sql
# Terminalden çıkmak için: exit;
cd "$(dirname "$0")/../.." || exit 1
bash lab/servis.sh baslat || { echo "EKSİK: lab servisleri başlamadı. Bu satırı sohbete kopyalayın."; exit 1; }
export SPARK_CONF_DIR="${PWD}/.lab/spark"
export PATH="/opt/lab/venv/bin:${PATH}"
exec spark-sql --conf spark.log.level=ERROR \
               --conf spark.sql.catalogImplementation=in-memory \
               --hiveconf hive.cli.print.header=true "$@"
