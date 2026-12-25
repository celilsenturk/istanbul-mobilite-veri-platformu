"""Uygulama 1 | Gece zinciri bir DAG olarak.

Köprü bakım ekibi her sabah köprülerin önceki günkü saatlik trafiğini görmek istiyor. Veri trafik API'sinden
geliyor: API önceki günün ölçümlerini gece yarısından sonra, sayfa sayfa veriyor. Zincirin adımları bugüne kadar
elle ve sırayla çalıştırıldı. Bu dosya aynı adımları beş görevli bir DAG olarak tanımlıyor.

Adımların birbirine ihtiyacı: arsiv ve bronze indirilen sayfaları kullanır, kalite bronze'u okur, silver yalnızca
kalite onaylarsa kurulur. Birbirini beklemesi gerekmeyen görevler aynı anda başlamalı.

Görev: dosyanın sonundaki ① ve ② yorumlarının altına görevlerin sırasını yazın ve dosyayı kaydedin (Ctrl+S).
Sonra DAG'ı arayüzden tetikleyin. Ayrıntılar oturumlar/09/OKU-BENI.md dosyasında.
"""
import os

from airflow.providers.standard.operators.bash import BashOperator
from airflow.sdk import DAG

KOK = os.environ["LAB_KOK"]  # deponun kökü: görevlerin komutları burada çalışır
GECE = "2024-02-06"          # bu uygulamada tek bir gece: 6 Şubat 2024 gecesi, 5 Şubat'ın ölçümleri

with DAG(
    dag_id="u9_1_zincir",
    schedule=None,              # zamanlama yok: DAG yalnızca elle tetiklenir
    default_args={"cwd": KOK},  # bütün görevlerin ortak ayarı
):
    # Her görev bir komut çalıştırır. task_id, görevin arayüzde görünen adıdır.
    indir = BashOperator(task_id="indir", bash_command=f"bash gece/indir.sh {GECE}")
    arsiv = BashOperator(task_id="arsiv", bash_command=f"bash gece/arsiv.sh {GECE}")
    bronze = BashOperator(task_id="bronze", bash_command=f"bash gece/duckdb.sh gece/bronze.sql {GECE}")
    kalite = BashOperator(task_id="kalite", bash_command=f"bash gece/duckdb.sh gece/kalite.sql {GECE}")
    silver = BashOperator(task_id="silver", bash_command="dbt-core run --project-dir gece/dbt --select trafik_gece")

    # Görevlerin sırası. a >> b: a başarıyla bitince b başlar. a >> [b, c]: a bitince b ve c birlikte başlar.
    # ① indir'in ardından başlayacak görevler

    # ② bronze'un ardından çalışacak görevler

