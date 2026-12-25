#!/bin/bash
# Oturum 9 | Hazırlık. Depo kökünde, komut terminalinde çalışır: bash oturumlar/09/hazirlik.sh
# 1. Lab servislerini sınar; kapalıysa başlatır.
# 2. Köprü hücreleri tablosunu sınar: lake.silver.kopru_hucre (26 satır). Yoksa kurar, doğruysa dokunmaz.
# 3. dbt'nin bağlantı dosyasını yazar (~/.dbt/profiles.yml) ve dbt ile Spark'ın kataloğa bağlandığını sınar.
#    Dosya lab kataloğunun gizli anahtarını taşır ve depoya girmez.
# 4. Airflow'un veritabanını kurar: lab'ın PostgreSQL'inde airflow veritabanı. Kuruluysa günceller, içindekilere
#    dokunmaz.
# Ardından ikinci terminalde Airflow açılır: bash oturumlar/09/airflow.sh
# Baştan almak için: bash oturumlar/09/hazirlik.sh sifirla
#   Oturumun üç tablosunu, indirilen sayfaları ve Airflow'un geçmişini siler. DAG dosyalarına dokunmaz.
#   Airflow açıksa önce Airflow terminalinde Ctrl+C ile kapatılır.
set -uo pipefail
cd "$(dirname "$0")/../.." || exit 1
export LAB_KOK="${PWD}"
source oturumlar/09/airflow.env
PSQL=(/usr/lib/postgresql/17/bin/psql -h "${LAB_KOK}/.lab/soket" -p 5432 -d postgres -v ON_ERROR_STOP=1 -qtA)

if [ ! -f .lab/ortam.env ] || [ ! -f oturumlar/09/kopru_hucre.csv ] || [ ! -f gece/dbt/dbt_project.yml ]; then
    echo "EKSİK: dosya depo kökünde çalışır ve önce make oturum N=09 gerekir. Bu satırı sohbete kopyalayın."
    exit 1
fi

if [ "${1:-}" = "sifirla" ]; then
    if curl -sf -o /dev/null --max-time 3 http://localhost:8080/api/v2/monitor/health; then
        echo "EKSİK: Airflow açık. Önce Airflow terminalinde Ctrl+C ile kapatın, sonra sıfırlamayı tekrarlayın."
        exit 1
    fi
fi

echo "1/4 Lab servisleri"
make -s baslat > /dev/null || { echo "EKSİK: lab servisleri başlamadı. Bu satırı sohbete kopyalayın."; exit 1; }

echo "2/4 Köprü hücreleri: lake.silver.kopru_hucre"
if [ "${1:-}" = "sifirla" ]; then
    SIL="$(duckdb -no-agent -noheader -list :memory: -c ".output /dev/null" -c ".read .lab/baglan.sql" -c ".output" \
           -c ".read oturumlar/09/sifirla.sql" 2>&1 | tail -1)"
    [ "${SIL}" = "TAMAM" ] || { echo "EKSİK: tablolar silinemedi (${SIL}). Bu satırı sohbete kopyalayın."; exit 1; }
    "${PSQL[@]}" -c "DROP DATABASE IF EXISTS airflow;" > /dev/null 2>&1 \
        || { echo "EKSİK: Airflow'un veritabanı silinemedi. Bu satırı sohbete kopyalayın."; exit 1; }
    rm -rf veri/trafik_gece veri/arsiv "${AIRFLOW_HOME}"
    echo "   Sıfırlandı: oturumun tabloları, indirilen sayfalar ve Airflow'un geçmişi silindi"
fi
DURUM="$(duckdb -no-agent -noheader -list :memory: -c ".output /dev/null" -c ".read .lab/baglan.sql" -c ".output" \
         -c ".read oturumlar/09/hazirlik.sql" 2>&1 | tail -1)"
[ "${DURUM}" = "TAMAM" ] || { echo "EKSİK: köprü hücreleri tablosu kurulamadı (${DURUM}). Bu satırı sohbete kopyalayın."; exit 1; }

echo "3/4 dbt ve Spark bağlantıları (Spark'ın açılması yarım dakika kadar sürer)"
set -a
source .lab/ortam.env
set +a
mkdir -p ~/.dbt
umask 077
cat > ~/.dbt/profiles.yml <<PROFIL
# dbt'nin bağlantı dosyası. oturumlar/09/hazirlik.sh yazdı; lab kataloğunun gizli anahtarını taşır, depoya girmez.
# lab: dbt Core projeleri (dbt ve gece/dbt). Tablolar lab kataloğuna (lake) yazılır.
lab:
  target: lab
  outputs:
    lab:
      type: duckdb
      path: ":memory:"
      threads: 1
      disable_transactions: true
      extensions: [httpfs, iceberg]
      settings:
        memory_limit: 2GB
        preserve_insertion_order: false
        autoinstall_known_extensions: false
      secrets:
        - type: iceberg
          name: polaris_gizli
          client_id: "${POLARIS_ISTEMCI}"
          client_secret: "${POLARIS_GIZLI}"
          oauth2_server_uri: http://localhost:8181/api/catalog/v1/oauth/tokens
          oauth2_scope: PRINCIPAL_ROLE:ALL
      attach:
        - path: lakehouse
          alias: lake
          type: iceberg
          options:
            secret: polaris_gizli
            uri: http://localhost:8181/api/catalog
            access_delegation_mode: none
            stage_create_tables: "false"

# statik: dbt v2, statik analiz örneği (oturumlar/05/statik). Veritabanına bağlanmaz.
statik:
  target: statik
  outputs:
    statik:
      type: duckdb
      path: ":memory:"
      threads: 1
PROFIL
umask 022
chmod 600 ~/.dbt/profiles.yml
DBT_CIKTISI="$(dbt-core debug --project-dir gece/dbt 2>&1)"
if ! grep -q "All checks passed" <<< "${DBT_CIKTISI}"; then
    echo "EKSİK: dbt kataloğa bağlanamadı. Aşağıdaki son satırları sohbete kopyalayın."
    tail -5 <<< "${DBT_CIKTISI}"
    exit 1
fi
SPARK_CIKTISI="$(bash gece/spark.sh -e "SELECT count(*) AS hucre FROM lake.silver.kopru_hucre;" 2>&1)"
if ! grep -qx "26" <<< "${SPARK_CIKTISI}"; then
    echo "EKSİK: Spark kataloğa bağlanamadı. Aşağıdaki son satırları sohbete kopyalayın."
    tail -5 <<< "${SPARK_CIKTISI}"
    exit 1
fi

echo "4/4 Airflow'un veritabanı: lab'ın PostgreSQL'inde airflow (ilk kurulum bir dakika kadar sürer)"
mkdir -p "${AIRFLOW_HOME}"
if ! "${PSQL[@]}" -c "SELECT 1 FROM pg_roles WHERE rolname = 'airflow'" 2>/dev/null | grep -q 1; then
    "${PSQL[@]}" -c "CREATE ROLE airflow LOGIN;" > /dev/null 2>&1 \
        || { echo "EKSİK: PostgreSQL'de airflow rolü açılamadı. Bu satırı sohbete kopyalayın."; exit 1; }
fi
if ! "${PSQL[@]}" -c "SELECT 1 FROM pg_database WHERE datname = 'airflow'" 2>/dev/null | grep -q 1; then
    "${PSQL[@]}" -c "CREATE DATABASE airflow OWNER airflow;" > /dev/null 2>&1 \
        || { echo "EKSİK: PostgreSQL'de airflow veritabanı açılamadı. Bu satırı sohbete kopyalayın."; exit 1; }
fi
SURUM="$(airflow version 2>/dev/null | tail -1)"
[ "${SURUM}" = "3.4.0" ] || { echo "EKSİK: Airflow bulunamadı ya da sürümü farklı (${SURUM:-yok}). Bu satırı sohbete kopyalayın."; exit 1; }
if ! airflow db migrate > "${AIRFLOW_HOME}/db_migrate.log" 2>&1; then
    echo "EKSİK: Airflow'un veritabanı kurulamadı. Aşağıdaki son satırları sohbete kopyalayın."
    tail -5 "${AIRFLOW_HOME}/db_migrate.log"
    exit 1
fi

echo "HAZIR: köprü hücreleri 26 satır, dbt ve Spark kataloğa bağlı, Airflow 3.4.0 veritabanı kuruldu"
echo "Sıradaki adım ikinci terminalde: bash oturumlar/09/airflow.sh"
