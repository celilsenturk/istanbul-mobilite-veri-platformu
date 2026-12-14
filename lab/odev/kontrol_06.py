"""Oturum 6'dan sonraki ödevin kontrolü.

Kullanım: make odev-kontrol N=06
Betik ödev dosyasını, köprü gold tablosunu ve haftalık karşılaştırma tablosunu sınar. Ardından ödev dosyasını Spark'ta
bir kez daha çalıştırır ve tablonun değişmediğini doğrular. Bütün adımlar TAMAM olduğunda altı haneli kanıt kodunu
yazar. Kanıt kodu ve depo bağlantısı Airtable'a yüklenir.
"""
import hashlib
import os
import re
import subprocess
import sys
from pathlib import Path

LAB_KOK = Path(os.environ.get("LAB_KOK", Path(__file__).resolve().parents[2]))
DURUM = LAB_KOK / ".lab"
DOSYA = "spark/kopru_haftalik.sql"
SAATLIK = (40083, 207834)  # lake.gold.kopru_saatlik: satır ve ölçüm toplamı
HAFTALIK_SATIR = 37226
KOLONLAR = ("kopru", "tarih", "saat", "ort_arac", "gecen_hafta", "fark")
SPARK_KOMUTU = ["bash", "oturumlar/06/spark.sh", "-f", DOSYA]


def baglanti():
    import duckdb
    b = duckdb.connect()
    b.execute((DURUM / "baglan.sql").read_text(encoding="utf-8"))
    return b


def tek(b, sorgu):
    return b.execute(sorgu).fetchall()[0][0]


def tablo_var(b, sema, tablo):
    return tek(b, f"SELECT count(*) FROM duckdb_tables() WHERE database_name = 'lake' AND schema_name = '{sema}' "
                  f"AND table_name = '{tablo}'") > 0


def yorumsuz(metin):
    """SQL metninden yorumları çıkarır: /* ... */ blokları ve -- ile başlayan satır sonları."""
    metin = re.sub(r"/\*.*?\*/", "", metin, flags=re.S)
    return "\n".join(satir.split("--")[0] for satir in metin.splitlines())


def not_cevaplari(metin):
    """Performans notunun cevaplanmamış sorularının numaraları. Cevap, sorunun Cevap: satırından bir sonraki
    soruya kadar olan yorum satırlarında durur."""
    bos = []
    for no in (1, 2, 3):
        m = re.search(rf"^--\s*{no}\.(.*?)(?=^--\s*{no + 1}\.|\Z)", metin, flags=re.S | re.M)
        cevap = ""
        if m:
            parca = m.group(1)
            i = parca.lower().find("cevap:")
            if i >= 0:
                cevap = " ".join(s.strip().lstrip("-").strip() for s in parca[i + 6:].splitlines())
        if len(re.sub(r"\W", "", cevap)) < 10:
            bos.append(str(no))
    return bos


def dosya():
    yol = LAB_KOK / DOSYA
    if not yol.exists():
        return False, f"{DOSYA} bulunamadı; dosya make oturum N=06 ile gelir"
    metin = yol.read_text(encoding="utf-8")
    sade = re.sub(r"\s+", " ", yorumsuz(metin)).lower()
    if not re.search(r"create (or replace )?table lake\.gold\.kopru_haftalik\b", sade):
        return False, f"{DOSYA} dosyasında lake.gold.kopru_haftalik tablosunu kuran CREATE yok"
    if "lake.gold.kopru_saatlik" not in sade:
        return False, "Adım 1 lake.gold.kopru_saatlik tablosunu okur"
    bos = not_cevaplari(metin)
    if bos:
        return False, f"performans notunda {', '.join(bos)}. sorunun cevabı boş; cevap Cevap: satırına yazılır"
    return True, "CREATE var, performans notunun üç sorusu cevaplı"


def saatlik(b):
    if not tablo_var(b, "gold", "kopru_saatlik"):
        return False, "lake.gold.kopru_saatlik bulunamadı; terminalde bash oturumlar/06/spark.sh -f spark/kopru_saatlik.sql"
    satir, olcum = b.execute("SELECT count(*), sum(olcum) FROM lake.gold.kopru_saatlik").fetchall()[0]
    if (satir, olcum) != SAATLIK:
        return False, (f"lake.gold.kopru_saatlik {satir} satır, {olcum} ölçüm; beklenen {SAATLIK[0]} satır, "
                       f"{SAATLIK[1]} ölçüm. Önce bash oturumlar/06/hazirlik.sh, sonra "
                       f"bash oturumlar/06/spark.sh -f spark/kopru_saatlik.sql")
    return True, f"{satir} satır, {olcum} ölçüm"


def haftalik(b):
    if not tablo_var(b, "gold", "kopru_haftalik"):
        return False, f"lake.gold.kopru_haftalik bulunamadı; dosya Spark'ta çalıştırılır: {' '.join(SPARK_KOMUTU)}", None
    kolonlar = {k[0].lower() for k in b.execute("SELECT * FROM lake.gold.kopru_haftalik LIMIT 0").description}
    eksik = [k for k in KOLONLAR if k not in kolonlar]
    if eksik:
        return False, f"tabloda kolon eksik: {', '.join(eksik)}", None
    satir, anahtar, bos = b.execute("SELECT count(*), count(DISTINCT (kopru, tarih, saat)), "
                                    "count(*) FILTER (WHERE gecen_hafta IS NULL) "
                                    "FROM lake.gold.kopru_haftalik").fetchall()[0]
    if bos:
        return False, (f"{bos} satırda gecen_hafta boş: 7 gün önceki satırı olmayan satırlar tabloya girmez; "
                       f"LEFT JOIN yerine JOIN"), None
    if satir != anahtar:
        return False, (f"{satir - anahtar} satır fazla: aynı köprü, gün ve saat birden çok satırda; join koşulunda "
                       f"köprü ve saat de eşleşir"), None
    yanlis = tek(b, """
        SELECT count(*)
        FROM lake.gold.kopru_haftalik h
        LEFT JOIN lake.gold.kopru_saatlik g
          ON g.kopru = h.kopru AND g.saat = h.saat AND g.tarih = CAST(h.tarih - INTERVAL 7 DAY AS DATE)
        WHERE g.kopru IS NULL OR abs(g.ort_arac - h.gecen_hafta) > 0.05""")
    if yanlis:
        return False, (f"{yanlis} satırda gecen_hafta, aynı köprünün 7 gün önceki aynı saatteki ort_arac değeri "
                       f"değil; tarih koşulu: date_sub(b.tarih, 7)"), None
    yanlis = tek(b, """
        SELECT count(*)
        FROM lake.gold.kopru_haftalik h
        LEFT JOIN lake.gold.kopru_saatlik b ON b.kopru = h.kopru AND b.saat = h.saat AND b.tarih = h.tarih
        WHERE b.kopru IS NULL OR abs(b.ort_arac - h.ort_arac) > 0.05
           OR abs(h.fark - (h.ort_arac - h.gecen_hafta)) > 0.06""")
    if yanlis:
        return False, f"{yanlis} satırda ort_arac ya da fark yanlış; fark = ort_arac - gecen_hafta", None
    if satir != HAFTALIK_SATIR:
        return False, (f"tabloda {satir} satır, beklenen {HAFTALIK_SATIR}: 7 gün önceki satırı olan her köprü, gün "
                       f"ve saat tabloda bulunur"), None
    dosya_sayisi = tek(b, "SELECT count(*) FROM iceberg_metadata('lake.gold.kopru_haftalik') "
                          "WHERE manifest_content = 'DATA' AND content = 'DATA' AND status <> 'DELETED'")
    if dosya_sayisi > 12:
        return False, (f"tablo {dosya_sayisi} dosyadan oluşuyor; 37 bin satırlık bir tablo için çok fazla. "
                       f"Uygulama 4'teki gibi partition kaldırılır"), None
    toplam = int(tek(b, "SELECT round(sum(fark)) FROM lake.gold.kopru_haftalik"))
    return True, f"{satir} satır, {dosya_sayisi} dosya; gecen_hafta ve fark doğru", (satir, toplam)


def durum(b):
    return b.execute("SELECT count(*), round(sum(fark)) FROM lake.gold.kopru_haftalik").fetchall()[0]


def tekrar():
    once = durum(baglanti())
    sonuc = subprocess.run(SPARK_KOMUTU, capture_output=True, text=True, cwd=LAB_KOK)
    cikti = (sonuc.stdout + "\n" + sonuc.stderr).splitlines()
    hatalar = [s.strip() for s in cikti if re.match(r"\s*(\[[A-Z_.]+\]|Error|.*Exception:)", s)]
    if sonuc.returncode != 0 or hatalar:
        ilk = hatalar[0] if hatalar else (cikti[-1] if cikti else f"çıkış kodu {sonuc.returncode}")
        ayrinti = f"dosya Spark'ta ikinci kez çalışırken hata verdi: {ilk[:220]}"
        if "ALREADY_EXISTS" in ilk:
            ayrinti += "; tablo CREATE OR REPLACE TABLE ile kurulur"
        return False, ayrinti
    sonra = durum(baglanti())
    if sonra != once:
        return False, f"ikinci çalıştırma tabloyu değiştirdi: satır {once[0]} → {sonra[0]}"
    return True, "dosya Spark'ta ikinci kez çalıştı; satır sayısı ve farkların toplamı değişmedi"


def main():
    os.chdir(LAB_KOK)
    print("Oturum 6 ödevi sınanıyor.\n")
    sonuclar = []
    tamam1, ayrinti1 = dosya()
    sonuclar.append(("Ödev dosyası", "TAMAM" if tamam1 else "HATA", ayrinti1))
    b = baglanti()
    tamam2, ayrinti2 = saatlik(b)
    sonuclar.append(("Köprü gold tablosu", "TAMAM" if tamam2 else "HATA", ayrinti2))
    if tamam2:
        tamam3, ayrinti3, sayilar = haftalik(b)
    else:
        tamam3, ayrinti3, sayilar = False, "gold tablosu TAMAM olduğunda sınanır", None
    sonuclar.append(("Haftalık tablo", "TAMAM" if tamam3 else ("HATA" if tamam2 else "-"), ayrinti3))
    b.close()
    if tamam1 and tamam2 and tamam3:
        print("Ödev dosyası Spark'ta ikinci kez çalışıyor (yarım dakika kadar sürer).\n")
        tamam4, ayrinti4 = tekrar()
        sonuclar.append(("Tekrar çalıştırma", "TAMAM" if tamam4 else "HATA", ayrinti4))
    else:
        tamam4 = False
        sonuclar.append(("Tekrar çalıştırma", "-", "ilk üç adım TAMAM olduğunda sınanır"))
    genislik = max(len(a) for a, _, _ in sonuclar)
    for ad, sonuc, ayrinti in sonuclar:
        print(f"  {ad:<{genislik}}  {sonuc:<5}  {ayrinti}")
    print()
    if tamam1 and tamam2 and tamam3 and tamam4:
        kullanici = os.environ.get("GITHUB_USER") or subprocess.run(["git", "config", "user.name"], capture_output=True,
                                                                    text=True).stdout.strip() or "bilinmiyor"
        kod = hashlib.sha256(f"odev-06|{kullanici}|{sayilar[0]}|{sayilar[1]}".encode()).hexdigest()[:6].upper()
        print(f"Ödev tamam. Kanıt kodu: {kod} (GitHub kullanıcısı: {kullanici})")
        sys.exit(0)
    print("Ödev tamamlanmadı. HATA satırındaki açıklama eksik adımı gösterir.")
    sys.exit(1)


if __name__ == "__main__":
    main()
