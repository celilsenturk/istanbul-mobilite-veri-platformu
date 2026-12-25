"""Oturum 9'dan sonraki ödevin kontrolü.

Kullanım: make odev-kontrol N=09
Airflow açık olmalı: ikinci terminalde bash oturumlar/09/airflow.sh. Betik ödev DAG'ını Airflow'un API'sinden okur:
dosyanın hatasız okunduğunu, zamanlamayı, görevleri ve sıralarını, 6-12 Şubat'ın çalıştırmalarını sınar. Ardından
bronze ve silver tablolarını sayar ve notun üç cevabına bakar. Bütün adımlar TAMAM olduğunda altı karakterlik kanıt
kodunu yazar. Kanıt kodu ve depo bağlantısı Airtable'a yüklenir.
"""
import hashlib
import json
import os
import re
import subprocess
import sys
import urllib.error
import urllib.request
from pathlib import Path

LAB_KOK = Path(os.environ.get("LAB_KOK", Path(__file__).resolve().parents[2]))
DURUM = LAB_KOK / ".lab"
API = "http://localhost:8080/api/v2"
DAG_ID = "odev_toplu_gece"
DOSYA = "dags/odev_toplu_gece.py"
VARLIK = "lake.silver.toplu_gece"
GECELER = [f"2024-02-{g:02d}" for g in range(6, 13)]
GOREVLER = {"dosyalar": ["dosya_indir"], "dosya_indir": ["bronze"], "bronze": ["kalite"], "kalite": ["silver"],
            "silver": []}
BRONZE = {"2024-02-06": 13863, "2024-02-07": 13829, "2024-02-08": 13945, "2024-02-09": 13979, "2024-02-10": 13977,
          "2024-02-11": 12527, "2024-02-12": 10967}
SILVER = (93087, 50432556)  # satır ve yolculuk toplamı


class Hata(Exception):
    pass


def istek(yol):
    try:
        with urllib.request.urlopen(API + yol, timeout=30) as yanit:
            return json.loads(yanit.read())
    except urllib.error.HTTPError as e:
        if e.code == 404:
            return None
        raise Hata(f"Airflow'un API'si {e.code} döndü: {yol}")
    except (urllib.error.URLError, OSError):
        raise Hata("Airflow kapalı: ikinci terminalde bash oturumlar/09/airflow.sh çalıştırılır, HAZIR satırından "
                   "sonra kontrol tekrarlanır")


def sayi(n):
    return f"{n:,}".replace(",", ".")


def airflow():
    saglik = istek("/monitor/health")
    sorunlu = [k for k in ("metadatabase", "scheduler", "dag_processor") if (saglik.get(k) or {}).get("status") != "healthy"]
    if sorunlu:
        return False, f"Airflow'un şu parçaları yanıt vermiyor: {', '.join(sorunlu)}"
    return True, "Airflow açık ve yanıt veriyor"


def dosya():
    yol = LAB_KOK / DOSYA
    if not yol.exists():
        return False, f"{DOSYA} bulunamadı; dosya make oturum N=09 ile gelir"
    hatalar = istek("/importErrors?limit=100") or {"import_errors": []}
    for h in hatalar["import_errors"]:
        if h.get("filename", "").endswith("odev_toplu_gece.py"):
            son = [s for s in (h.get("stack_trace") or "").strip().splitlines() if s.strip()]
            return False, f"Airflow dosyayı okuyamadı: {(son[-1] if son else 'hata').strip()[:150]}"
    if istek(f"/dags/{DAG_ID}") is None:
        return False, f"Airflow'da {DAG_ID} adlı DAG yok; dag_id satırı değişmemeli. Dosya kaydedildi mi (Ctrl+S)?"
    return True, f"{DOSYA} hatasız okunuyor"


def yapi():
    d = istek(f"/dags/{DAG_ID}/details")
    if d.get("timetable_summary") != "30 3 * * *":
        return False, f"zamanlama {d.get('timetable_summary') or 'yok'}; zincir her gece 03.30'da çalışmalı"
    if not str(d.get("start_date") or "").startswith("2024-02-05T21:00"):
        return False, "start_date 6 Şubat 2024 00.00 (İstanbul) olmalı"
    if not str(d.get("end_date") or "").startswith("2024-02-12T20:59"):
        return False, "end_date 12 Şubat 2024 23.59 (İstanbul) olmalı"
    if d.get("catchup"):
        return False, "catchup=False olmalı: kaçırılan geceler kendiliğinden çalışmamalı"
    if d.get("max_active_runs") != 1:
        return False, f"max_active_runs {d.get('max_active_runs')}; geceler birer birer çalışmalı: 1"
    gorevler = {g["task_id"]: g for g in istek(f"/dags/{DAG_ID}/tasks")["tasks"]}
    if set(gorevler) != set(GOREVLER):
        eksik = sorted(set(GOREVLER) - set(gorevler))
        fazla = sorted(set(gorevler) - set(GOREVLER))
        parca = []
        if eksik:
            parca.append("eksik görev: " + ", ".join(eksik))
        if fazla:
            parca.append("beklenmeyen görev: " + ", ".join(fazla))
        return False, "; ".join(parca)
    for ad, sonraki in GOREVLER.items():
        if sorted(gorevler[ad]["downstream_task_ids"]) != sonraki:
            return False, (f"{ad} görevinden sonra gelen: {gorevler[ad]['downstream_task_ids'] or 'yok'}; "
                           f"beklenen: {sonraki or 'yok'}")
    if not gorevler["dosya_indir"]["is_mapped"]:
        return False, "dosya_indir her ulaşım türü için ayrı çalışmalı: dosya_indir.expand(tur=dosyalar())"
    if (gorevler["dosya_indir"].get("retries") or 0) < 1:
        return False, "dosya_indir yeniden denenmiyor: default_args içinde retries ve retry_delay"
    if (gorevler["kalite"].get("retries") or 0) != 0:
        return False, "kalite yeniden denenmemeli: kalite görevinde retries=0"
    varliklar = istek("/assets?limit=100")["assets"]
    ureten = [(t["dag_id"], t["task_id"]) for v in varliklar if v["name"] == VARLIK for t in v["producing_tasks"]]
    if (DAG_ID, "silver") not in ureten:
        return False, f"silver görevi {VARLIK} varlığını güncellemiyor: outlets=[TOPLU]"
    return True, "her gece 03.30; dosyalar > dosya_indir (türe göre) > bronze > kalite > silver; silver TOPLU'yu günceller"


def calistirmalar():
    runs = istek(f"/dags/{DAG_ID}/dagRuns?limit=100")["dag_runs"]
    gece_run = {}
    for r in runs:
        tarih = (r.get("logical_date") or "")[:16]
        for g in GECELER:
            if tarih == f"{g}T00:30":
                gece_run[g] = r
    eksik = [g[5:] for g in GECELER if g not in gece_run]
    if eksik:
        return False, (f"şu gecelerin çalıştırması yok: {', '.join(eksik)}. Arayüzde geriye dönük çalıştırma: "
                       f"Başlangıç 2024/02/06, Bitiş 2024/02/12")
    basarisiz = [g[5:] for g in GECELER if gece_run[g]["state"] != "success"]
    if basarisiz:
        return False, f"şu geceler başarılı bitmedi: {', '.join(basarisiz)}; görevin kaydı (Günlükler) nedeni yazar"
    for g in GECELER:
        gorevler = istek(f"/dags/{DAG_ID}/dagRuns/{gece_run[g]['dag_run_id']}/taskInstances?limit=50")["task_instances"]
        bronze = next((t for t in gorevler if t["task_id"] == "bronze"), None)
        komut = ((bronze or {}).get("rendered_fields") or {}).get("bash_command", "")
        if g not in komut:
            return False, f"{g[5:]} gecesinin bronze komutu o gecenin tarihini taşımıyor: GECE = \"{{{{ ds }}}}\""
        if g == "2024-02-10":
            karayolu = [t for t in gorevler if t["task_id"] == "dosya_indir"
                        and ((t.get("rendered_fields") or {}).get("op_kwargs") or {}).get("tur") == "karayolu"]
            if not karayolu or karayolu[0]["try_number"] < 2:
                return False, "10 Şubat gecesinde karayolu dosyasının yeniden denendiği görünmüyor"
    return True, "6-12 Şubat'ın yedi gecesi başarılı; 10 Şubat'ta karayolu dosyası ikinci denemede indi"


def tablolar():
    import duckdb
    b = duckdb.connect()
    b.execute((DURUM / "baglan.sql").read_text(encoding="utf-8"))
    try:
        gece = dict(b.execute("SELECT strftime(_gece, '%Y-%m-%d'), count(*) FROM lake.bronze.toplu_gece "
                              "GROUP BY 1").fetchall())
        satir, yolculuk = b.execute("SELECT count(*), sum(number_of_passage) FROM lake.silver.toplu_gece").fetchone()
    except Exception as e:
        ilk = next((s.strip() for s in str(e).splitlines() if s.strip()), type(e).__name__)
        return False, f"tablolar okunamadı: {ilk[:150]}", None
    finally:
        b.close()
    farkli = [g[5:] for g in GECELER if gece.get(g) != BRONZE[g]]
    if farkli or set(gece) - set(GECELER):
        return False, f"lake.bronze.toplu_gece beklenenden farklı; farklı geceler: {', '.join(farkli) or 'fazla gece'}", None
    if (satir, int(yolculuk or 0)) != SILVER:
        return False, (f"lake.silver.toplu_gece {sayi(satir)} satır, {sayi(int(yolculuk or 0))} yolculuk; beklenen "
                       f"{sayi(SILVER[0])} satır, {sayi(SILVER[1])} yolculuk"), None
    return True, f"bronze 7 gece, silver {sayi(satir)} satır ve {sayi(int(yolculuk))} yolculuk", (satir, int(yolculuk))


def kucuk(metin):
    return metin.replace("İ", "i").replace("I", "ı").lower()


def cevap_sorunu(no, cevap):
    c = kucuk(cevap)
    if no == 1:
        if not re.search(r"\b(2|iki|ikinci)\b", c) or not re.search(r"504|gateway|zaman aşımı|timeout|time out", c):
            return ("1. sorunun cevabında 10 Şubat'taki deneme sayısı ya da ilk denemenin hatası yok; ikisi de "
                    "dosya_indir görevinin günlüğünde yazar")
    elif no == 2:
        if not re.search(r"2024-02-05|02-05|\b0?5\s*(şubat|subat)|\b0?5[./]0?2\b", c):
            return "2. sorunun cevabında {{ ds }}'nin vereceği tarih yok"
    elif no == 3:
        if "schedule" not in c:
            return "3. sorunun cevabında schedule satırı yok"
        if not re.search(r"schedule\s*=\s*\[\s*(asset\s*\(|[a-zçğıöşü_])", c):
            return "3. sorunun cevabındaki schedule satırı raporu tablonun güncellenmesine bağlamıyor"
    return None


def not_cevaplari():
    metin = (LAB_KOK / DOSYA).read_text(encoding="utf-8")
    bos, sorunlar = [], []
    for no in (1, 2, 3):
        m = re.search(rf"^#\s*{no}\.(.*?)(?=^#\s*{no + 1}\.|\Z)", metin, flags=re.S | re.M)
        cevap = ""
        if m:
            parca = m.group(1)
            i = parca.lower().find("cevap:")
            if i >= 0:
                cevap = " ".join(s.strip().lstrip("#").strip() for s in parca[i + 6:].splitlines())
        if len(re.sub(r"\W", "", cevap)) < 20:
            bos.append(str(no))
        else:
            sorun = cevap_sorunu(no, cevap)
            if sorun:
                sorunlar.append(sorun)
    if bos:
        return False, f"notta {', '.join(bos)}. sorunun cevabı boş; cevap Cevap: satırının altına # ile yazılır"
    if sorunlar:
        return False, "; ".join(sorunlar)
    return True, "üç sorunun cevabı yazılmış; sorunun istediği bilgi her cevapta var"


def github_kullanicisi():
    if os.environ.get("GITHUB_USER", "").strip():
        return os.environ["GITHUB_USER"].strip()
    adres = subprocess.run(["git", "config", "--get", "remote.origin.url"], capture_output=True,
                           text=True).stdout.strip()
    m = re.search(r"github\.com[:/]([^/]+)/", adres)
    if m:
        return m.group(1)
    return subprocess.run(["git", "config", "user.name"], capture_output=True, text=True).stdout.strip() or "bilinmiyor"


def main():
    os.chdir(LAB_KOK)
    print("Oturum 9 ödevi sınanıyor.\n")
    adimlar = [("Airflow", airflow), ("DAG dosyası", dosya), ("DAG yapısı", yapi), ("Çalıştırmalar", calistirmalar)]
    sonuclar, hepsi, sayilar = [], True, None
    for ad, islem in adimlar:
        if not hepsi:
            sonuclar.append((ad, "-", "önceki adım TAMAM olduğunda sınanır"))
            continue
        try:
            tamam, ayrinti = islem()
        except Hata as e:
            tamam, ayrinti = False, str(e)
        sonuclar.append((ad, "TAMAM" if tamam else "HATA", ayrinti))
        hepsi = hepsi and tamam
    tamam, ayrinti, sayilar = tablolar()
    sonuclar.append(("Tablolar", "TAMAM" if tamam else "HATA", ayrinti))
    hepsi = hepsi and tamam
    tamam, ayrinti = not_cevaplari() if (LAB_KOK / DOSYA).exists() else (False, f"{DOSYA} bulunamadı")
    sonuclar.append(("Not", "TAMAM" if tamam else "HATA", ayrinti))
    hepsi = hepsi and tamam
    genislik = max(len(a) for a, _, _ in sonuclar)
    for ad, sonuc, ayrinti in sonuclar:
        print(f"  {ad:<{genislik}}  {sonuc:<5}  {ayrinti}")
    print()
    if hepsi:
        kullanici = github_kullanicisi()
        kod = hashlib.sha256(f"odev-09|{kullanici}|{sayilar[0]}|{sayilar[1]}".encode()).hexdigest()[:6].upper()
        print(f"Ödev tamam. Kanıt kodu: {kod} (GitHub kullanıcısı: {kullanici})")
        sys.exit(0)
    print("Ödev tamamlanmadı. HATA satırındaki açıklama eksik adımı gösterir.")
    sys.exit(1)


if __name__ == "__main__":
    main()
