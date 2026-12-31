# =====================================================================
# veritabani.py  -  SQL Server ile konuşan her şey burada
#
#   sorgu(sql, parametreler)  -> SELECT çalıştırır, satır listesi döndürür
#   tek(sql, parametreler)    -> sadece ilk satırı döndürür (yoksa None)
#   rapor(sql, parametreler)  -> ağır rapor sorgularını canlı sitede hafızada tutar
#   islem_yap(sql, parametreler, db_kullanici)
#                             -> bir PROSEDÜRÜ, giriş yapan kişinin
#                                veritabanı kullanıcısı olarak çalıştırır
#
# Sayfalar (uygulama.py) tablolara doğrudan INSERT/UPDATE/DELETE yazmaz:
#   okurken VIEW / FONKSİYON, değiştirirken PROSEDÜR kullanır.
# =====================================================================

import os
import re
import threading
import time
from decimal import Decimal

import pyodbc

# AYNI KOD HEM BİLGİSAYARDA HEM CANLI SİTEDE ÇALIŞIR:
#   Bilgisayarda ortam değişkeni yoktur  -> yerel SQL Server'a Windows hesabıyla bağlanır.
#   Azure'da ortam değişkenleri tanımlıdır -> Azure SQL'e kullanıcı adı ve şifreyle bağlanır.
# Şifre bu dosyada YAZMAZ; Azure'daki ayarlar sayfasında (Environment variables) durur.
SUNUCU = os.environ.get("ETICARET_SUNUCU", r"localhost\SQLEXPRESS")
VERITABANI = os.environ.get("ETICARET_DB", "ETicaretDB")
KULLANICI = os.environ.get("ETICARET_KULLANICI")
SIFRE = os.environ.get("ETICARET_SIFRE", "")
CANLI = KULLANICI is not None          # canlı sitede miyiz?

if CANLI:
    # Şifre süslü paranteze alınır ki içindeki ; gibi işaretler metni bozmasın
    KIMLIK = f"UID={KULLANICI};PWD={{{SIFRE.replace('}', '}}')}}};Encrypt=yes;"
else:
    # Trusted_Connection=yes -> Windows hesabınla bağlan (şifre gerekmez)
    KIMLIK = "Trusted_Connection=yes;TrustServerCertificate=yes;"

BAGLANTI_METNI = (
    "DRIVER={ODBC Driver 18 for SQL Server};"
    f"SERVER={SUNUCU};"
    f"DATABASE={VERITABANI};"
    f"{KIMLIK}"
)

DENEME_SAYISI = 10       # uyuyan veritabanı için en fazla kaç kez denensin
BEKLEME = 8              # iki deneme arasında kaç saniye beklensin


def baglan():
    """Veritabanına bağlanır. Ücretsiz Azure veritabanı kullanılmayınca uyur ve ilk
    bağlantıda 40613 hatası verip uyanmaya başlar; bu durumda bekleyip yeniden deneriz."""
    for deneme in range(1, DENEME_SAYISI + 1):
        try:
            # autocommit=True: her komut kendi başına kalıcı olur.
            # (Transaction'ları zaten prosedürlerin içinde biz yönetiyoruz.)
            return pyodbc.connect(BAGLANTI_METNI, autocommit=True)
        except pyodbc.Error as hata:
            uyuyor = "40613" in str(hata)
            if not uyuyor or deneme == DENEME_SAYISI:
                raise
            time.sleep(BEKLEME)


# HAZIR BAĞLANTILAR: Azure'a her bağlanış 1-2 saniye sürer. Canlı sitede okuma bittikten sonra
# bağlantıyı kapatmayıp burada bekletiriz; sıradaki okuma onu kullanır. Bilgisayarda gerek yoktur.
# Veri değiştiren işlemler (islem_yap) başka bir role geçtiği için hep yeni bağlantı açar.
BAGLANTI_OMRU = 100                    # bu kadar saniye kullanılmayan bağlantı kapatılır
EN_FAZLA_BOS = 4
_bos_baglantilar = []                  # (bağlantı, bırakıldığı an)


def _bostan_al():
    while _bos_baglantilar:
        try:
            baglanti, birakildi = _bos_baglantilar.pop()
        except IndexError:             # son bağlantıyı aynı anda başka bir istek aldı
            return None
        if time.time() - birakildi < BAGLANTI_OMRU:
            return baglanti
        _kapat(baglanti)
    return None


def _kapat(baglanti):
    try:
        baglanti.close()
    except pyodbc.Error:               # zaten kopmuş
        pass


def sorgu(sql, parametreler=()):
    """Okuma sorgusu çalıştırır, sonucu sözlük listesi olarak döndürür.
    Örnek: [{"SaticiID": 1, "MagazaAdi": "Mağaza 0001"}, {...}, ...]
    '?' işaretleri parametrelerle doldurulur (SQL injection'a karşı güvenli yol)."""
    baglanti = _bostan_al() if CANLI else None
    if baglanti:
        try:
            satirlar = _calistir(baglanti, sql, parametreler)
        except pyodbc.Error:           # bağlantı beklerken kopmuş olabilir: aşağıda yenisiyle dene
            _kapat(baglanti)
            baglanti = None
    if not baglanti:
        baglanti = baglan()
        try:
            satirlar = _calistir(baglanti, sql, parametreler)
        except BaseException:
            _kapat(baglanti)
            raise
    if CANLI and len(_bos_baglantilar) < EN_FAZLA_BOS:
        _bos_baglantilar.append((baglanti, time.time()))
    else:
        _kapat(baglanti)
    return satirlar


def _calistir(baglanti, sql, parametreler):
    imlec = baglanti.cursor()
    try:
        imlec.execute(sql, parametreler)

        # Prosedürler bazen önce boş sonuçlar döndürür; ilk gerçek tabloya ilerle
        while imlec.description is None:
            if not imlec.nextset():
                return []

        sutunlar = [sutun[0] for sutun in imlec.description]
        satirlar = []
        for satir in imlec.fetchall():
            # SQL'in DECIMAL tipi Python'a "Decimal" olarak gelir; float'a çeviriyoruz
            degerler = [float(d) if isinstance(d, Decimal) else d for d in satir]
            satirlar.append(dict(zip(sutunlar, degerler)))
        return satirlar
    finally:
        imlec.close()


def tek(sql, parametreler=()):
    """Sorgunun sadece ilk satırını döndürür; sonuç yoksa None."""
    satirlar = sorgu(sql, parametreler)
    return satirlar[0] if satirlar else None


# AĞIR RAPORLAR: Genel bakış gibi sayfalar 100 bin siparişi baştan toplar. Canlı sitedeki
# küçük veritabanı bunu her açılışta hesaplarsa sayfa çok yavaşlar. Bu yüzden sonuç hafızada
# tutulur ve hemen gösterilir. Bilgisayarda (yerelde) hafıza kullanılmaz, sorgu her seferinde çalışır.
RAPOR_OMRU = 600                       # sonuç en fazla kaç saniye taze sayılsın
_hafiza = {}                           # (sql, parametreler) -> {"satirlar", "bitis", "yenileniyor"}
_hafiza_kilidi = threading.RLock()     # aynı rapor aynı anda iki kez hesaplanmasın


def _raporu_yenile(anahtar):
    try:
        satirlar = sorgu(*anahtar)
        _hafiza[anahtar] = {"satirlar": satirlar, "bitis": time.time() + RAPOR_OMRU, "yenileniyor": False}
    except pyodbc.Error:               # yenilenemezse eski sonuç kalsın, sonraki istekte yine denensin
        _hafiza[anahtar]["yenileniyor"] = False


def rapor(sql, parametreler=()):
    """sorgu() gibi satır listesi döndürür, ama canlı sitede sonucu hafızada tutar.
    Süresi dolan rapor arka planda yenilenir; ziyaretçi beklemez."""
    if not CANLI:
        return sorgu(sql, parametreler)
    anahtar = (sql, parametreler)
    with _hafiza_kilidi:
        kayit = _hafiza.get(anahtar)
        if kayit is None:              # ilk kez isteniyor: hesaplanana kadar beklenir
            kayit = {"satirlar": sorgu(sql, parametreler), "bitis": time.time() + RAPOR_OMRU, "yenileniyor": False}
            _hafiza[anahtar] = kayit
        elif time.time() > kayit["bitis"] and not kayit["yenileniyor"]:
            kayit["yenileniyor"] = True
            threading.Thread(target=_raporu_yenile, args=(anahtar,), daemon=True).start()
    return kayit["satirlar"]


def hata_metni(hata):
    """SQL Server hata mesajından sadece bizim yazdığımız kısmı ayıklar.
    Örnek: '...[SQL Server]Yetersiz stok! ... (50001) (SQLExecDirectW)'"""
    metin = str(hata.args[1]) if len(hata.args) > 1 else str(hata)
    if "[SQL Server]" in metin:
        metin = metin.split("[SQL Server]")[-1]
    metin = re.sub(r"\s*\(\d+\)\s*\(SQL\w+\)\s*$", "", metin)
    if "permission was denied" in metin:          # SQL Server'ın yetki hatası (Msg 229)
        metin = "Bu işlem için yetkiniz yok; SQL Server işlemi engelledi."
    return metin


def kimlikli(sql, db_kullanici):
    """Bir prosedür çağrısını, giriş yapan kişinin VERİTABANI KULLANICISI olarak çalışacak hale getirir.
      EXECUTE AS USER -> bu satırdan sonrası o kullanıcının yetkileriyle çalışır
      REVERT          -> eski kimliğe (uygulamanın kendi bağlantısına) geri dön
    Hata olursa da (CATCH) önce REVERT yapılır, sonra hata aynen (THROW) uygulamaya iletilir.
    Kullanıcı adını SQL'e doğrudan yazabiliyoruz çünkü klavyeden gelmiyor;
    hesaplar.py'deki sabit listeden geliyor."""
    return f"""EXECUTE AS USER = '{db_kullanici}';
BEGIN TRY
{sql.strip()}
END TRY
BEGIN CATCH
    REVERT;
    THROW;
END CATCH;
REVERT;"""


def islem_yap(sql, parametreler, db_kullanici):
    """Bir prosedürü giriş yapan kişinin kimliğiyle çalıştırır.
    Başarılıysa (True, sonuç satırları), hatalıysa (False, hata mesajı) döndürür."""
    try:
        baglanti = baglan()
        try:
            satirlar = _calistir(baglanti, kimlikli(sql, db_kullanici), parametreler)
        finally:
            _kapat(baglanti)
        for kayit in list(_hafiza.values()):     # veri değişti: raporlar bir sonraki açılışta yenilensin
            kayit["bitis"] = 0
        return True, satirlar
    except pyodbc.Error as hata:
        return False, hata_metni(hata)
