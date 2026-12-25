#!/bin/bash
# Gece zinciri | indir: trafik API'sinin bir gecelik yanıtını veri/trafik_gece klasörüne indirir.
# Kullanım:  bash gece/indir.sh 2024-02-06      gecenin bütün sayfaları, sırayla
#            bash gece/indir.sh 2024-02-06 3    yalnızca 3. sayfa
# API kayıtları sayfa sayfa verir: bir sayfada en çok 200 kayıt. Gecenin kaç sayfa olduğunu ilk sayfadaki total
# (toplam kayıt) ve limit (sayfa sınırı) alanları söyler.
# Lab'da API'nin kayıtlı yanıtları oturumlar/09/api klasöründe durur; bir sayfanın inmesi iki saniye sürer.
# Kayıtlı yanıtlar iki gecenin aksaklığını da taşır; ayrıntısı oturumlar/09/api/OKU-BENI.md dosyasında.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
GECE="${1:-}"
SAYFA="${2:-}"
API=oturumlar/09/api
HEDEF=veri/trafik_gece
PY=/opt/lab/venv/bin/python
[ -x "${PY}" ] || PY=python3

if ! [[ "${GECE}" =~ ^2024-02-[0-9]{2}$ ]] || [ ! -f "${API}/${GECE}_sayfa1.json" ]; then
    echo "HATA: API'de '${GECE}' gecesi yok. Kayıtlı geceler: 2024-02-06 ile 2024-02-12 arası."
    exit 1
fi
mkdir -p "${HEDEF}"
# Airflow görevin kaçıncı denemesi olduğunu AIRFLOW_CTX_TRY_NUMBER değişkeniyle verir. Airflow dışında 1 sayılır.
DENEME="${AIRFLOW_CTX_TRY_NUMBER:-1}"

sayfa_sayisi() {
    "${PY}" -c "import json, math, sys
r = json.load(open(sys.argv[1], encoding='utf-8'))['result']
print(math.ceil(r['total'] / r['limit']))" "${API}/${GECE}_sayfa1.json"
}

indir() {
    local s="$1" toplam="$2" dosya="${GECE}_sayfa$1.json"
    sleep 2
    # Kayıtlı aksaklıklar: 9 Şubat gecesi 3. sayfa ilk istekte, 12 Şubat gecesi 4. sayfa ilk üç istekte hata verir.
    if { [ "${GECE}" = "2024-02-09" ] && [ "${s}" = "3" ] && [ "${DENEME}" -le 1 ]; } ||
       { [ "${GECE}" = "2024-02-12" ] && [ "${s}" = "4" ] && [ "${DENEME}" -le 3 ]; }; then
        echo "HATA: API ${s}. sayfa için 503 Service Unavailable döndü (${GECE} gecesi, ${DENEME}. deneme)."
        return 1
    fi
    if [ ! -f "${API}/${dosya}" ]; then
        echo "HATA: ${GECE} gecesinde ${s}. sayfa yok; gecenin ${toplam} sayfası var."
        return 1
    fi
    cp "${API}/${dosya}" "${HEDEF}/${dosya}"
    local kayit
    kayit="$("${PY}" -c "import json, sys; print(len(json.load(open(sys.argv[1], encoding='utf-8'))['result']['records']))" "${HEDEF}/${dosya}")"
    echo "sayfa ${s}/${toplam} indi: ${kayit} kayıt -> ${HEDEF}/${dosya}"
}

TOPLAM_SAYFA="$(sayfa_sayisi)"
if [ -n "${SAYFA}" ]; then
    indir "${SAYFA}" "${TOPLAM_SAYFA}" || exit 1
else
    # Bütün gece: önce gecenin eski sayfaları silinir, sonra sayfalar sırayla iner.
    rm -f "${HEDEF}/${GECE}"_sayfa*.json
    for s in $(seq 1 "${TOPLAM_SAYFA}"); do
        indir "${s}" "${TOPLAM_SAYFA}" || exit 1
    done
    echo "${GECE} gecesi indi: ${TOPLAM_SAYFA} sayfa."
fi
