"""Oturum 4'ten sonraki ödevin kontrolü.

Kullanım: make odev-kontrol N=04
Betik ödev dosyasını ve trafik silver tablosunu sınar. Ardından dosyayı bir kez daha çalıştırır ve tablonun
değişmediğini doğrular. Bütün adımlar TAMAM olduğunda altı haneli kanıt kodunu yazar. Kanıt kodu ve depo
bağlantısı Airtable'a yüklenir.
"""
import hashlib
import os
import re
import subprocess
import sys
from pathlib import Path

LAB_KOK = Path(os.environ.get("LAB_KOK", Path(__file__).resolve().parents[2]))
DURUM = LAB_KOK / ".lab"
DOSYA = "sql/silver/trafik.sql"
KOLONLAR = ("DATE_TIME, LATITUDE, LONGITUDE, GEOHASH, MINIMUM_SPEED, MAXIMUM_SPEED, AVERAGE_SPEED, "
            "NUMBER_OF_VEHICLES")
DONEMLER = [  # ad, kaynak dosya, başlangıç, bitiş, satır yoksa ipucu
    ("Ocak", "trafik_2024_01.csv.gz", "2024-01-01", "2024-02-01",
     "Adım 3'teki backfill lake.bronze.trafik tablosunun Ocak satırlarını alır"),
    ("1 Şubat", "trafik_2024_02.csv.gz", "2024-02-01", "2024-02-02",
     "görünüm veri/api/trafik_1_subat klasörünü de okur"),
    ("2 Şubat", "trafik_2024_02.csv.gz", "2024-02-02", "2024-02-03",
     "görünüm veri/api/trafik_2_subat klasörünü de okur"),
]


def baglanti():
    import duckdb
    b = duckdb.connect()
    b.execute((DURUM / "baglan.sql").read_text(encoding="utf-8"))
    return b


def tek(b, sorgu, parametre=None):
    return b.execute(sorgu, parametre or []).fetchall()[0][0]


def tablo_var(b, sema, tablo):
    return tek(b, "SELECT count(*) FROM duckdb_tables() WHERE database_name = 'lake' AND schema_name = ? "
                  "AND table_name = ?", [sema, tablo]) > 0


def yorumsuz(metin):
    """SQL metninden yorumları çıkarır: /* ... */ blokları ve -- ile başlayan satır sonları."""
    metin = re.sub(r"/\*.*?\*/", "", metin, flags=re.S)
    return "\n".join(satir.split("--")[0] for satir in metin.splitlines())


def anahtar_eksik(sade):
    """Her MERGE INTO lake.silver.trafik ifadesinin ON satırı ve USING içindeki tekilleştirme (PARTITION BY ya da
    DISTINCT ON) DATE_TIME ile GEOHASH'i birlikte taşır. ON satırında GEOHASH eksikse tablo bu veride yine doğru
    görünür; hata, geç saatler ayrı bir çalıştırmada geldiğinde ortaya çıkar. Bu yüzden dosyanın metni sınanır."""
    for m in re.finditer(r"merge into lake\.silver\.trafik\b(.*?)\bwhen\b", sade):
        bas = m.group(1)
        on = re.search(r".*\bon\b(.*)$", bas)
        on_satiri = on.group(1) if on else ""
        if not ("date_time" in on_satiri and "geohash" in on_satiri):
            return ("MERGE'ün ON satırında DATE_TIME ve GEOHASH birlikte olmalı: "
                    "ON h.DATE_TIME = k.DATE_TIME AND h.GEOHASH = k.GEOHASH")
        tekiller = re.findall(r"partition by(.*?)order by", bas) + re.findall(r"distinct on ?\((.*?)\)", bas)
        for tekil in tekiller:
            if not ("date_time" in tekil and "geohash" in tekil):
                return ("tekilleştirmede DATE_TIME ve GEOHASH birlikte olmalı: PARTITION BY DATE_TIME, GEOHASH")
    return None


def dosya():
    yol = LAB_KOK / DOSYA
    if not yol.exists():
        return False, f"{DOSYA} bulunamadı; dosya make oturum N=04 ile gelir"
    sade = re.sub(r"\s+", " ", yorumsuz(yol.read_text(encoding="utf-8"))).lower()
    if not re.search(r"merge into lake\.silver\.trafik\b", sade):
        return False, f"{DOSYA} dosyasında lake.silver.trafik tablosuna MERGE yok"
    if re.search(r"(drop table( if exists)?|create or replace table) lake\.silver\.trafik\b", sade):
        return False, "dosya lake.silver.trafik tablosunu silip yeniden kuruyor; tablo CREATE TABLE IF NOT EXISTS ile kurulur"
    eksik = anahtar_eksik(sade)
    if eksik:
        return False, eksik
    return True, "MERGE var, anahtar DATE_TIME ve GEOHASH, tablo silinmiyor"


def tablo(b):
    if not tablo_var(b, "silver", "trafik"):
        return False, "lake.silver.trafik bulunamadı; DuckDB'de .read sql/silver/trafik.sql", None
    kolonlar = {k[0] for k in b.execute("SELECT * FROM lake.silver.trafik LIMIT 0").description}
    eksik = [k for k in KOLONLAR.split(", ") + ["_cekim_zamani"] if k not in kolonlar]
    if eksik:
        return False, f"tabloda kolon eksik: {', '.join(eksik)}", None
    satir, anahtar = b.execute("SELECT count(*), count(DISTINCT (DATE_TIME, GEOHASH)) "
                               "FROM lake.silver.trafik").fetchall()[0]
    if satir != anahtar:
        return False, (f"{satir - anahtar} satır fazla: aynı ölçüm birden fazla satırda; MERGE'ün kaynağı "
                       f"ölçüm başına tek satıra indirilir"), None
    disarida = tek(b, "SELECT count(*) FROM lake.silver.trafik WHERE DATE_TIME < TIMESTAMP '2024-01-01' "
                      "OR DATE_TIME >= TIMESTAMP '2024-02-03'")
    if disarida:
        return False, f"tabloda Ocak, 1 Şubat ve 2 Şubat dışında {disarida} satır var", None
    sayilar = []
    for ad, kaynak, bas, bit, ipucu in DONEMLER:
        kosul = f"DATE_TIME >= TIMESTAMP '{bas}' AND DATE_TIME < TIMESTAMP '{bit}'"
        t = f"SELECT {KOLONLAR} FROM lake.silver.trafik WHERE {kosul}"
        c = f"SELECT {KOLONLAR} FROM read_csv('{LAB_KOK / 'veri' / kaynak}') WHERE {kosul}"
        tabloda, kaynakta = tek(b, f"SELECT count(*) FROM ({t})"), tek(b, f"SELECT count(*) FROM ({c})")
        if tabloda == 0:
            return False, f"{ad}: tabloda satır yok; {ipucu}", None
        eksik_satir = tek(b, f"SELECT count(*) FROM ({c} EXCEPT {t})")
        fazla_satir = tek(b, f"SELECT count(*) FROM ({t} EXCEPT {c})")
        if eksik_satir or fazla_satir:
            ayrinti = (f"{ad}: tabloda {tabloda} satır, kaynak dosyada {kaynakta}; {eksik_satir} kaynak satırı "
                       f"tabloda yok, {fazla_satir} tablo satırının değerleri kaynakta yok")
            saat = tek(b, f"SELECT count(DISTINCT DATE_TIME) FROM lake.silver.trafik WHERE {kosul}")
            if tabloda == saat < kaynakta:
                ayrinti += "; her saatten tek ölçüm kalmış: tekilleştirmede DATE_TIME ve GEOHASH birlikte olmalı"
            elif ad != "Ocak" and fazla_satir:
                ayrinti += "; aynı ölçümün en son çekimi kazanır"
            return False, ayrinti, None
        sayilar.append(f"{ad} {tabloda}")
    arac = tek(b, "SELECT sum(NUMBER_OF_VEHICLES) FROM lake.silver.trafik")
    return True, f"{satir} satır ({', '.join(sayilar)}), kaynakla fark yok", (satir, arac)


def durum(b):
    return b.execute("SELECT count(*), sum(NUMBER_OF_VEHICLES), "
                     "(SELECT count(*) FROM iceberg_snapshots('lake.silver.trafik')) "
                     "FROM lake.silver.trafik").fetchall()[0]


def tekrar():
    once = durum(baglanti())
    metin = (LAB_KOK / DOSYA).read_text(encoding="utf-8")
    # DuckDB'nin nokta komutları (.pager, .timer gibi) yalnızca DuckDB ekranında çalışır; burada atlanır.
    sql = "\n".join(s for s in metin.splitlines() if not s.lstrip().startswith("."))
    try:
        baglanti().execute(sql)
    except Exception as hata:
        ilk = str(hata).strip().splitlines()[0]
        ayrinti = f"dosya ikinci kez çalışırken hata verdi: {ilk}"
        if "does not exist" in ilk:
            ayrinti += "; dosya kullandığı görünümü ve makroyu kendisi tanımlar"
        return False, ayrinti
    sonra = durum(baglanti())
    if sonra != once:
        ayrinti = (f"ikinci çalıştırma tabloyu değiştirdi: satır {once[0]} → {sonra[0]}, "
                   f"snapshot {once[2]} → {sonra[2]}")
        if sonra[0] == once[0]:
            ayrinti += "; eşleşen satır yalnızca daha yeni bir çekimle güncellenir"
        return False, ayrinti
    return True, "dosya ikinci kez çalıştı; satır, araç ve snapshot sayısı değişmedi"


def main():
    os.chdir(LAB_KOK)
    print("Oturum 4 ödevi sınanıyor.\n")
    sonuclar = []
    tamam1, ayrinti1 = dosya()
    sonuclar.append(("Ödev dosyası", "TAMAM" if tamam1 else "HATA", ayrinti1))
    tamam2, ayrinti2, sayilar = tablo(baglanti())
    sonuclar.append(("Trafik silver tablosu", "TAMAM" if tamam2 else "HATA", ayrinti2))
    if tamam1 and tamam2:
        print("Ödev dosyası ikinci kez çalışıyor.\n")
        tamam3, ayrinti3 = tekrar()
        sonuclar.append(("Tekrar çalıştırma", "TAMAM" if tamam3 else "HATA", ayrinti3))
    else:
        tamam3 = False
        sonuclar.append(("Tekrar çalıştırma", "-", "ilk iki adım TAMAM olduğunda sınanır"))
    genislik = max(len(a) for a, _, _ in sonuclar)
    for ad, sonuc, ayrinti in sonuclar:
        print(f"  {ad:<{genislik}}  {sonuc:<5}  {ayrinti}")
    print()
    if tamam1 and tamam2 and tamam3:
        kullanici = os.environ.get("GITHUB_USER") or subprocess.run(["git", "config", "user.name"], capture_output=True,
                                                                    text=True).stdout.strip() or "bilinmiyor"
        kod = hashlib.sha256(f"odev-04|{kullanici}|{sayilar[0]}|{sayilar[1]}".encode()).hexdigest()[:6].upper()
        print(f"Ödev tamam. Kanıt kodu: {kod} (GitHub kullanıcısı: {kullanici})")
        sys.exit(0)
    print("Ödev tamamlanmadı. HATA satırındaki açıklama eksik adımı gösterir.")
    sys.exit(1)


if __name__ == "__main__":
    main()
