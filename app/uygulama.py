# =====================================================================
# uygulama.py  -  E-Ticaret Sipariş ve Satıcı Yönetim Paneli (Flask)
#
# NASIL ÇALIŞIR?
#   Flask küçük bir web sunucusudur. Tarayıcı bir adres ister (ör. /stok-takibi),
#   Flask o adrese bağlı Python fonksiyonunu çalıştırır. Fonksiyon veritabanından
#   veriyi okur ve bir HTML şablonunu (templates klasörü) bu veriyle doldurup
#   tarayıcıya geri gönderir.
#
#     @app.route("/stok-takibi")   -> "bu adres açılınca alttaki fonksiyonu çalıştır"
#     render_template("x.html", ...)-> templates/x.html dosyasını veriyle doldur
#     request.args / request.form  -> adres çubuğundan / formdan gelen değerler
#     session                      -> giriş yapan kullanıcıyı hatırlayan oturum
#     redirect(...)                -> tarayıcıyı başka bir adrese yönlendir
#
# KLASÖRLER:
#   veritabani.py  -> SQL Server bağlantısı, sorgu ve prosedür çağırma
#   hesaplar.py    -> giriş hesapları ve rolleri
#   templates/     -> HTML sayfaları
#   static/        -> stil.css (görünüm) ve animasyonlar.js (animasyonlar)
#
# ÇALIŞTIRMAK İÇİN (VS Code terminalinde, proje klasöründeyken):
#   python app/uygulama.py      ->  tarayıcıda http://localhost:5000
# =====================================================================

import os
import threading
from datetime import date, datetime

import pyodbc
from flask import Flask, abort, flash, redirect, render_template, request, session, url_for

import hesaplar
import veritabani as db

app = Flask(__name__)
# Oturum bilgisi tarayıcıda bir çereze yazılır; bu anahtar çerezi imzalar ki
# kimse "ben yöneticiyim" diye çerezi elle değiştiremesin.
# Canlı sitede anahtar Azure ayarlarından okunur. Bilgisayarda her açılışta yeni anahtar
# üretildiği için uygulama yeniden başlayınca tekrar giriş gerekir.
app.secret_key = os.environ.get("ETICARET_ANAHTAR") or os.urandom(24)

# Menüdeki sayfalar: (görünen ad, fonksiyon adı)
MENU = [
    ("Genel bakış", "genel"),
    ("Satıcılar", "saticilar"),
    ("Yeni sipariş", "yeni_siparis"),
    ("Sipariş yönetimi", "siparis_yonetimi"),
    ("Stok takibi", "stok_takibi"),
    ("Kayıtlar", "kayitlar"),
]


# ---------------------------------------------------------------------
# 1) YARDIMCILAR: oturum, yetki, sayı biçimi, grafik
# ---------------------------------------------------------------------
def aktif_kullanici():
    return session.get("kullanici")


def sayfa_izni(sayfa_adi):
    """Giriş yapılmadıysa giriş sayfasına yönlendirir.
    Bu rol bu sayfayı göremiyorsa 403 (yasak) hatası verir.
    Sorun yoksa None döndürür."""
    kullanici = aktif_kullanici()
    if kullanici is None:
        return redirect(url_for("giris"))
    if sayfa_adi not in kullanici["sayfalar"]:
        abort(403)
    return None


def sayi(deger, ondalik=0):
    """1234567.8 -> '1.234.568' (Türkçe binlik ayracı)"""
    if deger is None:
        return "–"
    metin = f"{deger:,.{ondalik}f}"
    return metin.replace(",", "X").replace(".", ",").replace("X", ".")


def hucre(deger):
    """Tablolardaki bir hücreyi ekranda nasıl yazacağımız."""
    if deger is None:
        return "–"
    if isinstance(deger, datetime):
        return deger.strftime("%Y-%m-%d %H:%M")
    if isinstance(deger, date):
        return deger.strftime("%Y-%m-%d")
    if isinstance(deger, float):
        return sayi(deger, 2)
    if isinstance(deger, int) and not isinstance(deger, bool):
        return sayi(deger)
    return str(deger)


# Şablonlarda {{ x | sayi }} ve {{ x | hucre }} diye kullanabilmek için
app.jinja_env.filters["sayi"] = sayi
app.jinja_env.filters["hucre"] = hucre


def cizgi_grafik(etiketler, degerler, genislik=640, yukseklik=230):
    """Değerlerden bir SVG çizgi grafiğinin nokta koordinatlarını hesaplar.
    SVG'de (0,0) sol üst köşedir; y aşağı doğru artar."""
    sol, sag, ust, alt = 64, 12, 12, 30
    if not degerler:
        return None
    en_buyuk = max(degerler) or 1
    adim = (genislik - sol - sag) / max(len(degerler) - 1, 1)

    noktalar = []
    for i, d in enumerate(degerler):
        x = sol + i * adim
        y = ust + (1 - d / en_buyuk) * (yukseklik - ust - alt)
        noktalar.append((round(x, 1), round(y, 1)))

    cizgi = " ".join(f"{x},{y}" for x, y in noktalar)
    taban = yukseklik - alt
    alan = f"{sol},{taban} {cizgi} {noktalar[-1][0]},{taban}"

    # Yatay kılavuz çizgileri (0, 1/3, 2/3, en büyük)
    kilavuzlar = []
    for oran in (0, 1 / 3, 2 / 3, 1):
        y = ust + (1 - oran) * (yukseklik - ust - alt)
        kilavuzlar.append({"y": round(y, 1), "metin": sayi(en_buyuk * oran)})

    # Alt etiketler: hepsi sığmaz, en fazla 8 tanesini yaz
    her_kac = max(1, len(etiketler) // 8)
    alt_etiketler = [{"x": noktalar[i][0], "metin": etiketler[i]}
                     for i in range(0, len(etiketler), her_kac)]

    return {"genislik": genislik, "yukseklik": yukseklik, "sol": sol, "sag": genislik - sag,
            "cizgi": cizgi, "alan": alan, "kilavuzlar": kilavuzlar, "etiketler": alt_etiketler,
            "son": noktalar[-1], "taban": taban}


@app.context_processor
def her_sayfaya_gonder():
    """Buradaki değişkenler her HTML şablonunda kullanılabilir (menü, kullanıcı...)."""
    kullanici = aktif_kullanici()
    menu = []
    if kullanici:
        menu = [(ad, fonk) for ad, fonk in MENU if ad in kullanici["sayfalar"]]
    return {"kullanici": kullanici, "menu": menu, "sunucu": "Azure SQL" if db.CANLI else db.SUNUCU, "veritabani_adi": db.VERITABANI}


def ilan_bilgisi(ilan_id):
    return db.tek("""
SELECT su.SaticiUrunID, u.UrunAdi, st.MagazaAdi, su.BirimFiyat, su.StokMiktari, su.KritikStok,
       dbo.fn_StokDurumu(su.StokMiktari, su.KritikStok) AS StokDurumu
FROM SaticiUrunleri su
JOIN Urunler   u  ON u.UrunID    = su.UrunID
JOIN Saticilar st ON st.SaticiID = su.SaticiID
WHERE su.SaticiUrunID = ?""", (ilan_id,))


# ---------------------------------------------------------------------
# ÜRÜN ARAMA (Yeni sipariş ve Stok takibi sayfaları ortak kullanır)
# ---------------------------------------------------------------------
SAYFA_BOYU = 20      # bir sayfada kaç ilan listelensin


def arama_degerleri():
    """Kullanıcının arama seçimlerini okur: aranan kelime, kategori, sayfa numarası.
    request.values = adres çubuğundan VEYA formdan gelen değerler."""
    v = request.values
    return {"ara": v.get("ara", "").strip(),
            "kategori": v.get("kategori", type=int),
            "sayfa": max(v.get("sayfa", 1, type=int), 1)}


def ilan_ara(arama, sadece_satilabilir=False):
    """vw_IlanArama view'ında arama yapar; bulunan ilanları sayfa sayfa döndürür.
    Koşulları bir listede biriktirip aralarına AND koyuyoruz. Kullanıcının yazdığı
    kelime SQL metnine eklenmez, '?' parametresi olarak gider (SQL injection'a karşı)."""
    kosullar = ["1 = 1"]                   # hiç seçim yoksa bütün ilanlar gelsin
    parametreler = []
    if sadece_satilabilir:                 # sipariş verirken: satışta ve stokta olanlar
        kosullar.append("SatistaMi = 1 AND StokMiktari > 0")
    if arama["kategori"]:
        kosullar.append("KategoriID = ?")
        parametreler.append(arama["kategori"])
    for kelime in arama["ara"].split():    # 'çanta aksesuar' -> iki kelime de geçmeli
        # LIKE'ta % _ [ özel işarettir; köşeli paranteze alınca normal harf sayılır
        for isaret in "[%_":
            kelime = kelime.replace(isaret, f"[{isaret}]")
        kosullar.append("AramaMetni LIKE ?")
        parametreler.append(f"%{kelime}%")
    nerede = " AND ".join(kosullar)

    toplam = db.tek(f"SELECT COUNT(*) AS Toplam FROM vw_IlanArama WHERE {nerede}", parametreler)["Toplam"]
    sayfa_sayisi = max((toplam + SAYFA_BOYU - 1) // SAYFA_BOYU, 1)     # yukarı yuvarlama
    arama["sayfa"] = min(arama["sayfa"], sayfa_sayisi)

    # OFFSET = baştan kaç satır atlansın, FETCH NEXT = sonra kaç satır alınsın
    ilanlar = db.sorgu(f"""
SELECT SaticiUrunID, UrunAdi, Kategori, MagazaAdi, BirimFiyat, StokMiktari, StokDurumu
FROM vw_IlanArama
WHERE {nerede}
ORDER BY SonGuncelleme DESC, SaticiUrunID
OFFSET ? ROWS FETCH NEXT ? ROWS ONLY""",
                       parametreler + [(arama["sayfa"] - 1) * SAYFA_BOYU, SAYFA_BOYU])

    kategoriler = db.sorgu("SELECT KategoriID, KategoriAdiTR FROM Kategoriler ORDER BY KategoriAdiTR")
    return {"ilanlar": ilanlar, "toplam": toplam, "sayfa_sayisi": sayfa_sayisi, "kategoriler": kategoriler}


# ---------------------------------------------------------------------
# 2) GİRİŞ / ÇIKIŞ
# ---------------------------------------------------------------------
@app.route("/giris", methods=["GET", "POST"])
def giris():
    hata = None
    if request.method == "POST":           # form gönderildi
        kullanici = hesaplar.giris_kontrol(request.form.get("kullanici_adi", ""),
                                           request.form.get("sifre", ""))
        if kullanici is None:
            hata = "Kullanıcı adı veya şifre hatalı."
        else:
            session.clear()
            session["kullanici"] = kullanici
            return redirect(url_for("ana_sayfa"))
    return render_template("giris.html", hata=hata, roller=hesaplar.rol_listesi())


@app.route("/cikis")
def cikis():
    session.clear()
    return redirect(url_for("giris"))


@app.route("/")
def ana_sayfa():
    """Giriş yapan kişiyi menüsündeki ilk sayfaya gönderir."""
    kullanici = aktif_kullanici()
    if kullanici is None:
        return redirect(url_for("giris"))
    for ad, fonk in MENU:
        if ad in kullanici["sayfalar"]:
            return redirect(url_for(fonk))
    abort(403)


# ---------------------------------------------------------------------
# 3) GENEL BAKIŞ
# ---------------------------------------------------------------------
SQL_OZET = """
SELECT (SELECT COUNT(*) FROM Siparisler)     AS SiparisSayisi,
       (SELECT COUNT(*) FROM Musteriler)     AS MusteriSayisi,
       (SELECT COUNT(*) FROM Saticilar)      AS SaticiSayisi,
       (SELECT SUM(Ciro) FROM vw_AylikSatis) AS ToplamCiro,
       (SELECT COUNT(*) FROM vw_KritikStok)  AS KritikIlanSayisi"""

SQL_KATEGORILER = "SELECT TOP 10 Kategori, Ciro FROM vw_KategoriSatis ORDER BY Ciro DESC"

# Verinin başı (2016) ve sonu (2018 sonu) çok az sipariş içeriyor;
# grafik yanıltmasın diye 100'den az siparişli ayları göstermiyoruz.
SQL_AYLIK = """
SELECT Donem, SiparisSayisi, Ciro FROM vw_AylikSatis
WHERE SiparisSayisi >= 100 ORDER BY Yil, Ay"""

SQL_EYALETLER = """
SELECT Bolge, Eyalet, MusteriSayisi, SiparisSayisi, Ciro
FROM vw_EyaletSatis ORDER BY Ciro DESC"""


@app.route("/genel")
def genel():
    engel = sayfa_izni("Genel bakış")
    if engel:
        return engel

    ozet = db.rapor(SQL_OZET)[0]
    kategoriler = db.rapor(SQL_KATEGORILER)
    aylik = db.rapor(SQL_AYLIK)
    grafik = cizgi_grafik([a["Donem"] for a in aylik], [a["Ciro"] for a in aylik])

    eyaletler = db.rapor(SQL_EYALETLER)

    vitrin = {
        "kartlar": [
            {"ad": "Sipariş", "deger": ozet["SiparisSayisi"]},
            {"ad": "Müşteri", "deger": ozet["MusteriSayisi"]},
            {"ad": "Satıcı", "deger": ozet["SaticiSayisi"]},
            {"ad": "Ciro (R$)", "deger": round(ozet["ToplamCiro"])},
            {"ad": "Kritik stok", "deger": ozet["KritikIlanSayisi"], "uyari": True},
        ],
        "kategoriler": [k["Kategori"] for k in kategoriler],
    }
    en_buyuk_kategori = max(k["Ciro"] for k in kategoriler) if kategoriler else 1
    en_buyuk_eyalet = max(e["Ciro"] for e in eyaletler) if eyaletler else 1

    return render_template("genel.html", vitrin=vitrin, grafik=grafik, kategoriler=kategoriler,
                           en_buyuk_kategori=en_buyuk_kategori, eyaletler=eyaletler,
                           en_buyuk_eyalet=en_buyuk_eyalet)


# ---------------------------------------------------------------------
# 4) SATICILAR
# ---------------------------------------------------------------------
# Kullanıcının seçimi SQL'e doğrudan yazılmaz; sadece bu listeden seçilir
SIRALAMALAR = {
    "ciro":   ("Ciro (yüksekten düşüğe)", "Ciro DESC"),
    "puan":   ("Ortalama puan (yüksekten düşüğe)", "OrtalamaPuan DESC"),
    "gec":    ("Geç teslim oranı (yüksekten düşüğe)", "GecTeslimYuzdesi DESC"),
    "kritik": ("Kritik ilan sayısı (yüksekten düşüğe)", "KritikIlanSayisi DESC"),
}


@app.route("/saticilar")
def saticilar():
    engel = sayfa_izni("Satıcılar")
    if engel:
        return engel

    siralama = request.args.get("siralama", "ciro")
    if siralama not in SIRALAMALAR:
        siralama = "ciro"

    liste = db.rapor(f"""
SELECT TOP 50 SaticiID, MagazaAdi, Sehir, Eyalet, SiparisSayisi, SatilanAdet, Ciro,
       KomisyonTutari, OrtalamaPuan, GecTeslimYuzdesi, IlanSayisi, KritikIlanSayisi
FROM vw_SaticiPerformansi
WHERE SiparisSayisi >= 20
ORDER BY {SIRALAMALAR[siralama][1]}""")

    satici_id = request.args.get("satici", 1, type=int)
    karneler = db.rapor("SELECT * FROM vw_SaticiPerformansi WHERE SaticiID = ?", (satici_id,))
    karne = karneler[0] if karneler else None
    urunler = []
    if karne:
        urunler = db.sorgu("SELECT * FROM dbo.fn_SaticininUrunleri(?) ORDER BY StokMiktari", (satici_id,))

    return render_template("saticilar.html", siralamalar=SIRALAMALAR, siralama=siralama, liste=liste,
                           satici_id=satici_id, karne=karne, urunler=urunler)


# ---------------------------------------------------------------------
# 5) YENİ SİPARİŞ
# ---------------------------------------------------------------------
SQL_SIPARIS = """
EXEC sp_SiparisOlustur @MusteriID = ?, @SaticiUrunID = ?, @Adet = ?,
                       @OdemeTipiID = ?, @TaksitSayisi = ?"""


@app.route("/yeni-siparis", methods=["GET", "POST"])
def yeni_siparis():
    engel = sayfa_izni("Yeni sipariş")
    if engel:
        return engel

    arama = arama_degerleri()

    if request.method == "POST":
        f = request.form
        degerler = {"musteri": f.get("musteri", 1, type=int), "ilan": f.get("ilan", type=int),
                    "adet": f.get("adet", 1, type=int), "odeme": f.get("odeme", 1, type=int),
                    "taksit": f.get("taksit", 1, type=int)}
        once = ilan_bilgisi(degerler["ilan"])
        if once is None:
            flash("Bu ilan bulunamadı. Listeden bir ürün seç.", "hata")
            return redirect(url_for("yeni_siparis"))

        basarili, sonuc = db.islem_yap(
            SQL_SIPARIS,
            (degerler["musteri"], degerler["ilan"], degerler["adet"], degerler["odeme"], degerler["taksit"]),
            aktif_kullanici()["db_kullanici"])
        sonra = ilan_bilgisi(degerler["ilan"])

        # Üst üste kaç kez başarısız denendiğini sayıyoruz: her denemede arabanın
        # yanında bir ünlem daha yanar. Başarılı siparişte sayaç sıfırlanır.
        if basarili:
            session["hata_sayisi"] = 0
            flash(f"Sipariş oluşturuldu. Sipariş No: {sonuc[0]['YeniSiparisID']}", "basari")
        else:
            session["hata_sayisi"] = session.get("hata_sayisi", 0) + 1
            flash(sonuc, "hata")

        session["raf"] = {"ilan": degerler["ilan"], "onceki": once["StokMiktari"],
                          "sonraki": sonra["StokMiktari"], "durum": "azalis" if basarili else "hata",
                          "unlem": session.get("hata_sayisi", 0)}
        # POST'tan sonra GET adresine yönlendiriyoruz (Post/Redirect/Get):
        # sayfa yenilenirse sipariş ikinci kez verilmesin diye.
        return redirect(url_for("yeni_siparis", **degerler, **arama))

    a = request.args
    degerler = {"musteri": a.get("musteri", 1, type=int), "ilan": a.get("ilan", type=int),
                "adet": a.get("adet", 1, type=int), "odeme": a.get("odeme", 1, type=int),
                "taksit": a.get("taksit", 1, type=int)}
    odeme_tipleri = db.sorgu("SELECT OdemeTipiID, TipAdi FROM OdemeTipleri ORDER BY OdemeTipiID")
    ilan = ilan_bilgisi(degerler["ilan"]) if degerler["ilan"] else None

    # Ürün seçilmediyse arama listesi, seçildiyse sipariş formu gösterilir
    sonuc = None if ilan else ilan_ara(arama, sadece_satilabilir=True)

    raf = None
    hareketler = []
    if ilan:
        raf = {"onceki": ilan["StokMiktari"], "sonraki": ilan["StokMiktari"], "durum": "sabit",
               "urun": ilan["UrunAdi"], "unlem": 0}
        son_islem = session.pop("raf", None)        # az önce bir sipariş denendiyse
        if son_islem and son_islem["ilan"] == degerler["ilan"]:
            raf.update(onceki=son_islem["onceki"], sonraki=son_islem["sonraki"],
                       durum=son_islem["durum"], unlem=son_islem["unlem"])
            hareketler = db.sorgu("""
SELECT TOP 3 HareketID, HareketTarihi, HareketTipi, Yon, Miktar, OncekiStok, SonrakiStok,
       SiparisID, Kullanici, Aciklama
FROM vw_StokHareketDetayi WHERE SaticiUrunID = ? ORDER BY HareketID DESC""", (degerler["ilan"],))

    return render_template("yeni_siparis.html", d=degerler, odeme_tipleri=odeme_tipleri,
                           ilan=ilan, raf=raf, hareketler=hareketler, arama=arama, sonuc=sonuc)


# ---------------------------------------------------------------------
# 6) SİPARİŞ YÖNETİMİ
# ---------------------------------------------------------------------
@app.route("/siparis-yonetimi", methods=["GET", "POST"])
def siparis_yonetimi():
    engel = sayfa_izni("Sipariş yönetimi")
    if engel:
        return engel
    db_kullanici = aktif_kullanici()["db_kullanici"]

    if request.method == "POST":
        siparis_id = request.form.get("siparis", type=int)
        if request.form.get("islem") == "iptal":
            basarili, sonuc = db.islem_yap("EXEC sp_SiparisIptal @SiparisID = ?", (siparis_id,), db_kullanici)
            if basarili:
                flash("Sipariş iptal edildi. Ürünler stoğa geri eklendi (trigger).", "basari")
            else:
                flash(sonuc, "hata")
        else:
            yeni_durum = request.form.get("yeni_durum", type=int)
            basarili, sonuc = db.islem_yap("EXEC sp_SiparisDurumGuncelle @SiparisID = ?, @YeniDurumID = ?",
                                           (siparis_id, yeni_durum), db_kullanici)
            if basarili:
                flash("Durum güncellendi.", "basari")
            else:
                flash(sonuc, "hata")
        return redirect(url_for("siparis_yonetimi", siparis=siparis_id))

    son_siparis = db.tek("SELECT MAX(SiparisID) AS Son FROM Siparisler")["Son"]
    siparis_id = request.args.get("siparis", son_siparis, type=int)
    durumlar = db.sorgu("SELECT DurumID, DurumAdi FROM SiparisDurumlari ORDER BY SiraNo")

    ozet = db.tek("SELECT * FROM vw_SiparisOzeti WHERE SiparisID = ?", (siparis_id,))
    urunler, gecmis, yol = [], [], None
    if ozet:
        urunler = db.sorgu("SELECT * FROM dbo.fn_SiparisDetayi(?)", (siparis_id,))
        gecmis = db.sorgu("""
SELECT g.DegisimTarihi, e.DurumAdi AS EskiDurum, y.DurumAdi AS YeniDurum, g.Aciklama
FROM SiparisDurumGecmisi g
LEFT JOIN SiparisDurumlari e ON e.DurumID = g.EskiDurumID
JOIN SiparisDurumlari y      ON y.DurumID = g.YeniDurumID
WHERE g.SiparisID = ?
ORDER BY g.GecmisID""", (siparis_id,))

        # Kargo yolculuğu animasyonu: normal akış durum 1..6, 7 ve 8 iptal türü
        adimlar = [d["DurumAdi"] for d in durumlar if d["DurumID"] <= 6]
        if ozet["Durum"] in adimlar:
            yol = {"adimlar": adimlar, "aktif": adimlar.index(ozet["Durum"]), "iptal": False}
        else:
            # İptal edildiyse kamyon, iptalden önceki son durakta durur ve titrer
            ulasilan = [g["YeniDurum"] for g in gecmis if g["YeniDurum"] in adimlar]
            son_durak = adimlar.index(ulasilan[-1]) if ulasilan else 0
            yol = {"adimlar": adimlar, "aktif": son_durak, "iptal": True}

    acik_siparisler = db.sorgu("""
SELECT TOP 20 s.SiparisID, d.DurumAdi AS Durum, s.SiparisTarihi, s.MusteriID
FROM Siparisler s
JOIN SiparisDurumlari d ON d.DurumID = s.DurumID
WHERE s.DurumID IN (1, 2, 3, 4, 5)
ORDER BY s.SiparisTarihi DESC""")

    return render_template("siparis_yonetimi.html", siparis_id=siparis_id, durumlar=durumlar, ozet=ozet,
                           urunler=urunler, gecmis=gecmis, yol=yol, acik_siparisler=acik_siparisler)


# ---------------------------------------------------------------------
# 7) STOK TAKİBİ
# ---------------------------------------------------------------------
@app.route("/stok-takibi", methods=["GET", "POST"])
def stok_takibi():
    engel = sayfa_izni("Stok takibi")
    if engel:
        return engel
    db_kullanici = aktif_kullanici()["db_kullanici"]
    arama = arama_degerleri()

    if request.method == "POST":
        ilan_id = request.form.get("ilan", type=int)
        once = ilan_bilgisi(ilan_id)
        if once is None:
            flash("Bu ilan bulunamadı. Listeden bir ürün seç.", "hata")
            return redirect(url_for("stok_takibi"))

        islem = request.form.get("islem")
        if islem == "ekle":
            basarili, sonuc = db.islem_yap("EXEC sp_StokEkle @SaticiUrunID = ?, @Miktar = ?, @Aciklama = ?",
                                           (ilan_id, request.form.get("miktar", type=int),
                                            request.form.get("aciklama", "")), db_kullanici)
            mesaj = "Stok eklendi."
        elif islem == "sayim":
            basarili, sonuc = db.islem_yap(
                "EXEC sp_StokSayimDuzelt @SaticiUrunID = ?, @SayilanStok = ?, @Aciklama = ?",
                (ilan_id, request.form.get("sayilan", type=int), request.form.get("aciklama", "")), db_kullanici)
            mesaj = "Sayım işlendi."
        else:
            basarili, sonuc = db.islem_yap("EXEC sp_FiyatGuncelle @SaticiUrunID = ?, @YeniFiyat = ?",
                                           (ilan_id, request.form.get("fiyat", type=float)), db_kullanici)
            mesaj = "Fiyat güncellendi, değişiklik loglandı."

        if basarili:
            flash(mesaj, "basari")
            sonra = ilan_bilgisi(ilan_id)
            if sonra["StokMiktari"] != once["StokMiktari"]:
                session["raf"] = {"ilan": ilan_id, "onceki": once["StokMiktari"], "sonraki": sonra["StokMiktari"],
                                  "durum": "artis" if sonra["StokMiktari"] > once["StokMiktari"] else "azalis"}
        else:
            flash(sonuc, "hata")
        return redirect(url_for("stok_takibi", ilan=ilan_id, **arama))

    ilan_id = request.args.get("ilan", type=int)
    ilan = ilan_bilgisi(ilan_id) if ilan_id else None
    sonuc = None if ilan else ilan_ara(arama)
    raf, gecmis, grafik = None, [], None
    if ilan:
        raf = {"onceki": ilan["StokMiktari"], "sonraki": ilan["StokMiktari"], "durum": "sabit",
               "urun": ilan["UrunAdi"], "unlem": 0}
        son_islem = session.pop("raf", None)
        if son_islem and son_islem["ilan"] == ilan_id:
            raf.update(onceki=son_islem["onceki"], sonraki=son_islem["sonraki"], durum=son_islem["durum"])
        gecmis = db.sorgu("SELECT * FROM dbo.fn_StokGecmisi(?) ORDER BY HareketTarihi, HareketID", (ilan_id,))
        grafik = cizgi_grafik([str(i + 1) for i in range(len(gecmis))], [g["SonrakiStok"] for g in gecmis])

    kritik = db.sorgu("SELECT TOP 100 * FROM vw_KritikStok ORDER BY StokMiktari, SaticiUrunID")

    return render_template("stok_takibi.html", ilan_id=ilan_id, ilan=ilan, raf=raf,
                           gecmis=list(reversed(gecmis)), grafik=grafik, kritik=kritik,
                           arama=arama, sonuc=sonuc)


# ---------------------------------------------------------------------
# 8) KAYITLAR (DENETİM)
# ---------------------------------------------------------------------
@app.route("/kayitlar")
def kayitlar():
    engel = sayfa_izni("Kayıtlar")
    if engel:
        return engel

    hareketler = db.sorgu("""
SELECT TOP 50 HareketID, HareketTarihi, MagazaAdi, UrunAdi, HareketTipi, Yon, Miktar,
       OncekiStok, SonrakiStok, SiparisID, Kullanici
FROM vw_StokHareketDetayi
ORDER BY HareketID DESC""")
    loglar = db.sorgu("SELECT TOP 50 * FROM DegisiklikLog ORDER BY LogID DESC")
    durum_gecmisi = db.sorgu("""
SELECT TOP 50 g.GecmisID, g.SiparisID, g.DegisimTarihi, e.DurumAdi AS EskiDurum,
       y.DurumAdi AS YeniDurum, g.Aciklama
FROM SiparisDurumGecmisi g
LEFT JOIN SiparisDurumlari e ON e.DurumID = g.EskiDurumID
JOIN SiparisDurumlari y      ON y.DurumID = g.YeniDurumID
ORDER BY g.GecmisID DESC""")

    return render_template("kayitlar.html", hareketler=hareketler, loglar=loglar, durum_gecmisi=durum_gecmisi)


# ---------------------------------------------------------------------
# 9) HATA SAYFALARI
# ---------------------------------------------------------------------
@app.errorhandler(403)
def yasak(_hata):
    return render_template("hata.html", baslik="Bu sayfaya erişim yetkin yok",
                           mesaj="Rolün bu sayfayı görmeye izin vermiyor."), 403


@app.errorhandler(pyodbc.Error)
def veritabani_hatasi(hata):
    if db.CANLI:                 # ziyaretçiye teknik ayrıntı gösterme; ayrıntı Azure günlüğüne yazılır
        app.logger.error("Veritabanı hatası: %s", hata)
        mesaj = "Veritabanı şu an uyanıyor olabilir. Bir dakika sonra sayfayı yenile."
    else:
        mesaj = (db.hata_metni(hata) + " — SQL Server (SQLEXPRESS) servisinin çalıştığından "
                 "ve ETicaretDB'nin kurulu olduğundan emin ol.")
    return render_template("hata.html", baslik="Veritabanına ulaşılamadı", mesaj=mesaj), 500


def raporlari_hazirla():
    """Canlı site açılır açılmaz ağır raporları arka planda hesaplar; ilk ziyaretçi beklemez."""
    for sql in (SQL_OZET, SQL_KATEGORILER, SQL_AYLIK, SQL_EYALETLER):
        try:
            db.rapor(sql)
        except pyodbc.Error as hata:
            app.logger.error("Rapor hazırlanamadı: %s", hata)


if db.CANLI:
    threading.Thread(target=raporlari_hazirla, daemon=True).start()

if __name__ == "__main__":
    print("Panel açılıyor: tarayıcıda http://localhost:5000 adresine git (kapatmak için Ctrl+C)")
    app.run(host="127.0.0.1", port=int(os.environ.get("PORT", 5000)), debug=False)
