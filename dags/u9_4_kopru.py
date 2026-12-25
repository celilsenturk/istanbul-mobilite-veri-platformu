"""Uygulama 4 | Köprü raporu: silver güncellenince kendiliğinden çalışan ikinci DAG.

Köprü raporunu (gold) Spark kuruyor. Rapor, silver tablosu her güncellendiğinde yeniden kurulmalı: zincir bir gece
geç bitse de, geçmiş bir gece yeniden çalıştırılsa da. Raporu bir saate bağlamak bunu sağlamaz.

Görev: ① schedule satırını, DAG'ın SILVER varlığı güncellenince çalışacağı biçimde değiştirin ve dosyayı kaydedin
(Ctrl+S). Sonra Uygulama 3'ün DAG'ında 10 Şubat gecesini temizleyin: gece baştan çalışır. Ayrıntılar oturumlar/09/OKU-BENI.md
dosyasında.
"""
import os

import pendulum
from airflow.providers.standard.operators.bash import BashOperator
from airflow.sdk import DAG, Asset

KOK = os.environ["LAB_KOK"]
SILVER = Asset("lake.silver.trafik_gece")  # Uygulama 3'te silver görevinin güncellediği tablo

with DAG(
    dag_id="u9_4_kopru",
    # ① SILVER güncellenince
    schedule=None,
    max_active_runs=1,
    default_args={"cwd": KOK, "retries": 1, "retry_delay": pendulum.duration(seconds=15)},
):
    kopru = BashOperator(task_id="kopru", bash_command="bash gece/spark.sh -f gece/kopru.sql")
