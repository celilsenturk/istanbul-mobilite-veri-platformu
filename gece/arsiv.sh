#!/bin/bash
# Gece zinciri | arsiv: gecenin ham API yanıtlarını veri/arsiv klasöründe tek bir sıkıştırılmış dosyada saklar.
# Bronze tablosu bir gün yeniden kurulmak istenirse API'ye yeniden gitmek gerekmez; yanıtlar arşivden okunur.
# Kullanım: bash gece/arsiv.sh 2024-02-06
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
GECE="${1:-}"
KAYNAK=veri/trafik_gece
shopt -s nullglob
SAYFALAR=("${KAYNAK}/${GECE}"_sayfa*.json)
if [ "${#SAYFALAR[@]}" -eq 0 ]; then
    echo "HATA: ${KAYNAK} klasöründe ${GECE} gecesinin sayfası yok. Önce indir görevi çalışır."
    exit 1
fi
mkdir -p veri/arsiv
ARSIV="veri/arsiv/trafik_gece_${GECE}.tar.gz"
tar -czf "${ARSIV}" -C "${KAYNAK}" "${SAYFALAR[@]##*/}" || exit 1
echo "arşivlendi: ${ARSIV}, ${#SAYFALAR[@]} sayfa, $(( $(stat -c %s "${ARSIV}") / 1024 )) KB"
