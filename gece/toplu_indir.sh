#!/bin/bash
# Ödev zinciri | toplu ulaşım dosyası indirir: bir gecenin bir ulaşım türüne ait dosyası veri/toplu_gece klasörüne.
# Kullanım: bash gece/toplu_indir.sh 2024-02-06 rayli      (türler: rayli, karayolu, deniz)
# Lab'da portalın kayıtlı dosyaları oturumlar/09/toplu klasöründe durur; bir dosyanın inmesi iki saniye sürer.
# Kayıtlı dosyalar bir gecenin aksaklığını taşır: 10 Şubat gecesi karayolu dosyası ilk istekte hata verir.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
GECE="${1:-}"
TUR="${2:-}"
PORTAL=oturumlar/09/toplu
HEDEF=veri/toplu_gece
DOSYA="${GECE}_${TUR}.csv.gz"
DENEME="${AIRFLOW_CTX_TRY_NUMBER:-1}"

if [ ! -f "${PORTAL}/${GECE}_liste.json" ]; then
    echo "HATA: portalda '${GECE}' gecesi yok. Kayıtlı geceler: 2024-02-06 ile 2024-02-12 arası."
    exit 1
fi
if [ ! -f "${PORTAL}/${DOSYA}" ]; then
    echo "HATA: ${GECE} gecesinde '${TUR}' dosyası yok. Gecenin dosyaları ${PORTAL}/${GECE}_liste.json listesinde."
    exit 1
fi
sleep 2
if [ "${GECE}" = "2024-02-10" ] && [ "${TUR}" = "karayolu" ] && [ "${DENEME}" -le 1 ]; then
    echo "HATA: portal ${DOSYA} için 504 Gateway Timeout döndü (${DENEME}. deneme)."
    exit 1
fi
mkdir -p "${HEDEF}"
cp "${PORTAL}/${DOSYA}" "${HEDEF}/${DOSYA}"
echo "indi: ${HEDEF}/${DOSYA}, $(( $(zcat "${HEDEF}/${DOSYA}" | wc -l) - 1 )) satır"
