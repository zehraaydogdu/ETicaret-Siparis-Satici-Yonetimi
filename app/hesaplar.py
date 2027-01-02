# =====================================================================
# hesaplar.py  -  Giriş hesapları
#
# FİKİR:
#   12_roller_yetkiler.sql dosyasında veritabanında 4 rol ve her role bağlı
#   birer kullanıcı oluşturmuştuk (kullanici_yonetici, kullanici_satici...).
#   Uygulamada da aynı 4 hesap var. Biri giriş yapınca:
#     1) Menüde sadece o rolün işine yarayan sayfalar görünür,
#        başka bir sayfanın adresini elle yazsa bile açılmaz (403).
#     2) Yaptığı her işlem (sipariş, stok ekleme...) veritabanında
#        O ROLÜN KULLANICISI olarak çalışır (EXECUTE AS USER, bkz. veritabani.py).
#        Yani yetkiyi asıl kontrol eden yine SQL Server'dır ve
#        StokHareketleri.Kullanici sütununa işlemi kimin yaptığı yazılır.
#
# ŞİFRELER:
#   Şifreleri kodun içinde açık yazmıyoruz; sadece "özetlerini" (SHA-256 hash)
#   saklıyoruz. Özet tek yönlüdür: şifreden özet hesaplanır ama özetten şifre
#   geri bulunamaz. Giriş yapılırken yazılan şifrenin özeti hesaplanıp
#   buradaki özetle karşılaştırılır.
#
#   Deneme hesapları:  yonetici / yonetici123     destek  / destek123
#                      satici   / satici123       analist / analist123
# =====================================================================

import hashlib

TUM_SAYFALAR = ["Genel bakış", "Satıcılar", "Yeni sipariş", "Sipariş yönetimi", "Stok takibi", "Kayıtlar"]

# kullanıcı adı -> şifre özeti, rol adı, veritabanındaki kullanıcı, görebileceği sayfalar
KULLANICILAR = {
    "yonetici": {
        "ozet": "6e4896950cae800fae0e3e1ae26f1ee90e9a70c7c30fb95715f28be0ce13eac0",
        "rol": "Yönetici",
        "db_kullanici": "kullanici_yonetici",
        "sayfalar": TUM_SAYFALAR,
    },
    "destek": {
        "ozet": "3a0e48f2aa84e269148db0c290858c5d0929e3e65316849d8430c9e4d404b0a1",
        "rol": "Müşteri Hizmetleri",
        "db_kullanici": "kullanici_musterihizmetleri",
        "sayfalar": ["Yeni sipariş", "Sipariş yönetimi"],
    },
    "satici": {
        "ozet": "8960075363f35d61db1e8c7fb234331a665ff53ec1dcf6ca4e0979c22c8d7f53",
        "rol": "Satıcı",
        "db_kullanici": "kullanici_satici",
        "sayfalar": ["Stok takibi"],
    },
    "analist": {
        "ozet": "49e1c5d8ef10c9da0f8813bebcc69cb0b540020e320b73a6eb3ac7eabe05f076",
        "rol": "Analist",
        "db_kullanici": "kullanici_analist",
        "sayfalar": ["Genel bakış", "Satıcılar"],
    },
}


def sifre_ozeti(sifre):
    """Şifrenin SHA-256 özetini (64 karakterlik bir metin) hesaplar."""
    return hashlib.sha256(sifre.encode("utf-8")).hexdigest()


def giris_kontrol(kullanici_adi, sifre):
    """Ad ve şifre doğruysa o kullanıcının bilgilerini, yanlışsa None döndürür."""
    ad = kullanici_adi.strip().lower()
    hesap = KULLANICILAR.get(ad)
    if hesap is None or sifre_ozeti(sifre.strip()) != hesap["ozet"]:
        return None
    return {
        "ad": ad,
        "rol": hesap["rol"],
        "db_kullanici": hesap["db_kullanici"],
        "sayfalar": hesap["sayfalar"],
    }


def rol_listesi():
    return [h["rol"] for h in KULLANICILAR.values()]
