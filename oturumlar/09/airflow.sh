#!/bin/bash
# Oturum 9 | Airflow terminali. Depo kökünde, ikinci terminalde çalışır: bash oturumlar/09/airflow.sh
# Airflow'un bütün parçalarını tek komutla açar (airflow standalone): API sunucusu ve arayüz, zamanlayıcı
# (scheduler), DAG işleyici (dag-processor) ve tetikleyici (triggerer). Görevler bu makinede, yerel yürütücüyle
# (LocalExecutor) çalışır. Airflow'un durum bilgisi lab'ın PostgreSQL'indeki airflow veritabanında durur.
# Ayarlar oturumlar/09/airflow.env dosyasında. Ayrıntılı kayıt .lab/log/airflow.log dosyasına yazılır.
# Terminal açık kaldıkça Airflow çalışır ve her dakika bir durum satırı yazar; bu satırlar Codespace'in boşta
# sayılıp durmasını da önler. Kapatmak için Ctrl+C.
set -uo pipefail
cd "$(dirname "$0")/../.." || exit 1
export LAB_KOK="${PWD}"
source oturumlar/09/airflow.env
SAGLIK=http://localhost:8080/api/v2/monitor/health
PY=/opt/lab/venv/bin/python
[ -x "${PY}" ] || PY=python3

if curl -sf -o /dev/null --max-time 3 "${SAGLIK}"; then
    echo "Airflow zaten açık. Başka bir terminalde çalışıyor olabilir: o terminal açık kalır, bu terminal kapatılabilir."
    exit 1
fi
make -s baslat > /dev/null || { echo "EKSİK: lab servisleri başlamadı. Bu satırı sohbete kopyalayın."; exit 1; }
if ! /usr/lib/postgresql/17/bin/psql -h "${LAB_KOK}/.lab/soket" -p 5432 -d airflow -qtAc \
        "SELECT 1 FROM alembic_version" 2>/dev/null | grep -q 1; then
    echo "EKSİK: Airflow'un veritabanı yok. Önce komut terminalinde: bash oturumlar/09/hazirlik.sh"
    exit 1
fi

mkdir -p .lab/log
KAYIT=.lab/log/airflow.log
echo "Airflow açılıyor; bir dakika kadar sürer. Ayrıntılı kayıt: ${KAYIT}"
setsid airflow standalone > "${KAYIT}" 2>&1 &
AIRFLOW_PID=$!

kapat() {
    trap - INT TERM HUP
    echo
    echo "Airflow kapatılıyor..."
    kill -TERM -- "-${AIRFLOW_PID}" 2> /dev/null
    for _ in $(seq 1 30); do
        kill -0 "${AIRFLOW_PID}" 2> /dev/null || break
        sleep 1
    done
    kill -KILL -- "-${AIRFLOW_PID}" 2> /dev/null
    echo "Airflow kapandı."
    exit "${1:-0}"
}
trap kapat INT TERM HUP

# Sağlık yanıtı: dört parçanın durumu. Hepsi sağlıklıysa boş satır, değilse sağlıksız parçaların adları.
saglik() {
    curl -sf --max-time 5 "${SAGLIK}" 2> /dev/null | "${PY}" -c "
import json, sys
ad = {'metadatabase': 'veritabanı', 'scheduler': 'zamanlayıcı', 'triggerer': 'tetikleyici', 'dag_processor': 'DAG işleyici'}
try:
    d = json.load(sys.stdin)
except Exception:
    print('yanıt yok'); sys.exit()
print(', '.join(ad[k] for k in ad if (d.get(k) or {}).get('status') != 'healthy'))" 2> /dev/null || echo "yanıt yok"
}

for _ in $(seq 1 180); do
    if ! kill -0 "${AIRFLOW_PID}" 2> /dev/null; then
        echo "EKSİK: Airflow açılamadı. Aşağıdaki son satırları sohbete kopyalayın."
        tail -5 "${KAYIT}"
        exit 1
    fi
    [ -z "$(saglik)" ] && break
    sleep 2
done
if [ -n "$(saglik)" ]; then
    echo "EKSİK: Airflow üç dakikada açılamadı ($(saglik)). Bu satırı sohbete kopyalayın."
    kapat 1
fi

if [ -n "${CODESPACE_NAME:-}" ]; then
    ADRES="https://${CODESPACE_NAME}-8080.${GITHUB_CODESPACES_PORT_FORWARDING_DOMAIN:-app.github.dev}/?lng=tr"
else
    ADRES="http://localhost:8080/?lng=tr"
fi
echo "HAZIR: Airflow arayüzü ${ADRES}"
echo "Bağlantı Ctrl tuşu basılıyken tıklanır (Mac'te Cmd). Bu terminal açık kalır; Airflow'u kapatmak için Ctrl+C."

while kill -0 "${AIRFLOW_PID}" 2> /dev/null; do
    sleep 60 &
    wait $!
    kill -0 "${AIRFLOW_PID}" 2> /dev/null || break
    EKSIK="$(saglik)"
    if [ -z "${EKSIK}" ]; then
        echo "$(TZ=Europe/Istanbul date +%H:%M) Airflow çalışıyor."
    else
        echo "$(TZ=Europe/Istanbul date +%H:%M) UYARI: ${EKSIK} yanıt vermiyor. Ayrıntı: ${KAYIT}"
    fi
done
echo "EKSİK: Airflow beklenmedik biçimde kapandı. Aşağıdaki son satırları sohbete kopyalayın."
tail -5 "${KAYIT}"
exit 1
