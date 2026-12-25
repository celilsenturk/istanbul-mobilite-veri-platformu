"""Uygulama 3 | Sayfa sayfa indirme: dinamik görevler ve yeniden deneme.

API'nin sayfa sayısı geceden geceye değişiyor: 6 Şubat gecesi 3 sayfa, sonraki geceler 4 sayfa. Uygulama 2'de bütün
sayfaları tek bir görev sırayla indirdi. 9 Şubat gecesi 3. sayfa hata verince görev yeniden denendi ve dört sayfa
baştan indi. 12 Şubat gecesi 4. sayfa üç denemede de inmedi ve zincir durdu.

Görev: ① indir satırını, her sayfayı ayrı bir görevin indireceği biçimde değiştirin; sayfa listesini sayfalar
görevi verir. Dosyayı kaydedin (Ctrl+S); sonra arayüzden 9-12 Şubat için geriye dönük çalıştırma başlatın.
Ayrıntılar oturumlar/09/OKU-BENI.md dosyasında.
"""
import json
import math
import os
from pathlib import Path

import pendulum
from airflow.providers.standard.operators.bash import BashOperator
from airflow.sdk import DAG, Asset, task

KOK = os.environ["LAB_KOK"]
GECE = "{{ ds }}"
API = Path(KOK, "oturumlar/09/api")        # API'nin kayıtlı yanıtları
SILVER = Asset("lake.silver.trafik_gece")  # silver görevinin güncellediği tablo; dördüncü blokta kullanılacak

with DAG(
    dag_id="u9_3_sayfalar",
    schedule="10 3 * * *",
    start_date=pendulum.datetime(2024, 2, 6, tz="Europe/Istanbul"),
    end_date=pendulum.datetime(2024, 2, 12, 23, 59, tz="Europe/Istanbul"),
    catchup=False,
    max_active_runs=1,
    default_args={"cwd": KOK, "retries": 2, "retry_delay": pendulum.duration(seconds=15)},
):

    @task
    def sayfalar(ds=None):
        """Gecenin ilk sayfasındaki total ve limit alanlarından sayfa listesini çıkarır: 674 kayıt, 200'lük
        sayfalar -> [1, 2, 3, 4]. Python fonksiyonunda gecenin tarihi Jinja'yla değil, ds parametresiyle gelir."""
        ilk = json.loads((API / f"{ds}_sayfa1.json").read_text(encoding="utf-8"))["result"]
        return list(range(1, math.ceil(ilk["total"] / ilk["limit"]) + 1))

    @task.bash
    def sayfa_indir(sayfa):
        """Tek bir sayfayı indirir. Fonksiyon, çalıştırılacak komutu döndürür."""
        return f"bash gece/indir.sh {GECE} {sayfa}"

    arsiv = BashOperator(task_id="arsiv", bash_command=f"bash gece/arsiv.sh {GECE}")
    bronze = BashOperator(task_id="bronze", bash_command=f"bash gece/duckdb.sh gece/bronze.sql {GECE}")
    kalite = BashOperator(task_id="kalite", bash_command=f"bash gece/duckdb.sh gece/kalite.sql {GECE}",
                          retries=0)  # veri hatası yeniden denemeyle düzelmez
    silver = BashOperator(task_id="silver", bash_command="dbt-core run --project-dir gece/dbt --select trafik_gece",
                          outlets=[SILVER])  # görev başarıyla bitince SILVER güncellenmiş sayılır

    # ① Her sayfa ayrı bir görevle
    indir = BashOperator(task_id="indir", bash_command=f"bash gece/indir.sh {GECE}")
    indir >> [arsiv, bronze]
    bronze >> kalite >> silver
