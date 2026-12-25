"""Uygulama 2 | Her gece 03.10: zamanlama ve geçmiş haftanın çalıştırılması.

Zincir artık her gece kendiliğinden çalışmalı. Köprü ekibi 6-12 Şubat haftasının raporlarını da istiyor: geçmiş
haftanın yedi gecesi birer kez çalıştırılacak.

Görev: ① schedule satırına, zinciri her gece 03.10'da çalıştıran cron ifadesini yazın. ② GECE satırındaki sabit
tarihi, çalıştırmanın mantıksal tarihini veren Jinja şablonuyla değiştirin. Dosyayı kaydedin (Ctrl+S); sonra
arayüzden 6-12 Şubat için geriye dönük çalıştırma başlatın. Ayrıntılar oturumlar/09/OKU-BENI.md dosyasında.
"""
import os

import pendulum
from airflow.providers.standard.operators.bash import BashOperator
from airflow.sdk import DAG

KOK = os.environ["LAB_KOK"]
# ② Çalıştırmanın mantıksal tarihi
GECE = "2024-02-06"

with DAG(
    dag_id="u9_2_zamanlama",
    # ① Her gece 03.10
    schedule=None,
    start_date=pendulum.datetime(2024, 2, 6, tz="Europe/Istanbul"),         # zincirin ilk gecesi
    end_date=pendulum.datetime(2024, 2, 12, 23, 59, tz="Europe/Istanbul"),  # son gece: API'nin kaydı 12 Şubat'ta biter
    catchup=False,                                                          # kaçırılan geceler kendiliğinden çalışmaz
    max_active_runs=1,                                                      # geceler birer birer, sırayla çalışır
    default_args={
        "cwd": KOK,
        "retries": 2,                                  # hata veren görev en çok iki kez yeniden denenir
        "retry_delay": pendulum.duration(seconds=15),  # denemeler arasında 15 saniye beklenir
    },
):
    indir = BashOperator(task_id="indir", bash_command=f"bash gece/indir.sh {GECE}")
    arsiv = BashOperator(task_id="arsiv", bash_command=f"bash gece/arsiv.sh {GECE}")
    bronze = BashOperator(task_id="bronze", bash_command=f"bash gece/duckdb.sh gece/bronze.sql {GECE}")
    kalite = BashOperator(task_id="kalite", bash_command=f"bash gece/duckdb.sh gece/kalite.sql {GECE}",
                          retries=0)  # veri hatası yeniden denemeyle düzelmez
    silver = BashOperator(task_id="silver", bash_command="dbt-core run --project-dir gece/dbt --select trafik_gece")

    indir >> [arsiv, bronze]
    bronze >> kalite >> silver
