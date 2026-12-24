/*   19 tablo, 6 grup:
     A) Konum        : Bolgeler, Eyaletler, Sehirler, PostaKodlari
     B) Kişiler      : Musteriler, Saticilar
     C) Ürün/Stok    : Kategoriler, Urunler, SaticiUrunleri,
                       HareketTipleri, StokHareketleri
     D) Sipariş      : SiparisDurumlari, Siparisler, SiparisKalemleri,
                       SiparisDurumGecmisi
     E) Ödeme/Yorum  : OdemeTipleri, Odemeler, Yorumlar
     F) Denetim      : DegisiklikLog

   KISALTMALAR
     PK_ = Primary Key  (birincil anahtar: satırı tek başına tanımlar)
     FK_ = Foreign Key  (yabancı anahtar: başka tablodaki satıra bağlar)
     UQ_ = Unique       (bu sütunda aynı değer iki kez olamaz)
     CK_ = Check        (değer bir kurala uymak zorunda, ör. Puan 1-5)
     DF_ = Default      (değer verilmezse otomatik konulan değer */

USE ETicaretDB;
GO

SET ANSI_NULLS ON; /* NULL'ı yanlış yazarsak sistem bir şey getirmesin diye */
SET QUOTED_IDENTIFIER ON; /* Çift tırnak ve tek tırnak görevlerini ayırmak için */
GO

DROP TABLE IF EXISTS dbo.DegisiklikLog;
DROP TABLE IF EXISTS dbo.StokHareketleri;
DROP TABLE IF EXISTS dbo.HareketTipleri;
DROP TABLE IF EXISTS dbo.Yorumlar;
DROP TABLE IF EXISTS dbo.Odemeler;
DROP TABLE IF EXISTS dbo.OdemeTipleri;
DROP TABLE IF EXISTS dbo.SiparisDurumGecmisi;
DROP TABLE IF EXISTS dbo.SiparisKalemleri;
DROP TABLE IF EXISTS dbo.Siparisler;
DROP TABLE IF EXISTS dbo.SiparisDurumlari;
DROP TABLE IF EXISTS dbo.SaticiUrunleri;
DROP TABLE IF EXISTS dbo.Urunler;
DROP TABLE IF EXISTS dbo.Kategoriler;
DROP TABLE IF EXISTS dbo.Saticilar;
DROP TABLE IF EXISTS dbo.Musteriler;
DROP TABLE IF EXISTS dbo.PostaKodlari;
DROP TABLE IF EXISTS dbo.Sehirler;
DROP TABLE IF EXISTS dbo.Eyaletler;
DROP TABLE IF EXISTS dbo.Bolgeler;
GO

/* A) KONUM TABLOLARI
   Bölge (1) ──< Eyalet (N) ──< Şehir (N)
   "1 bölgede çok eyalet, 1 eyalette çok şehir var" = Bire-Çok (1-N) ilişki.
   Şehir adını her müşteri satırında tekrar yazmak yerine şehirleri
   ayrı tabloda bir kez tutuyoruz -> NORMALİZASYON (tekrarı önlemek). */

-- Brezilya'nın 5 coğrafi bölgesi (Kuzey, Kuzeydoğu, ...).
CREATE TABLE dbo.Bolgeler (
    BolgeID     TINYINT       IDENTITY(1,1) NOT NULL, /* SQL oto numaralandırıyor */
    BolgeAdi    NVARCHAR(30)  NOT NULL,
    CONSTRAINT PK_Bolgeler          PRIMARY KEY (BolgeID),
    CONSTRAINT UQ_Bolgeler_BolgeAdi UNIQUE (BolgeAdi)
);

-- Brezilya'nın 27 eyaleti. Olist verisinde sadece kısa kod var (SP, RJ...).
CREATE TABLE dbo.Eyaletler (
    EyaletID    TINYINT       IDENTITY(1,1) NOT NULL,
    BolgeID     TINYINT       NOT NULL,
    EyaletKodu  CHAR(2)       NOT NULL,
    EyaletAdi   NVARCHAR(50)  NOT NULL,
    CONSTRAINT PK_Eyaletler            PRIMARY KEY (EyaletID),
    CONSTRAINT UQ_Eyaletler_EyaletKodu UNIQUE (EyaletKodu),
    CONSTRAINT FK_Eyaletler_Bolgeler   FOREIGN KEY (BolgeID) REFERENCES dbo.Bolgeler (BolgeID)
);

-- Farklı eyaletlerde aynı isimde şehir olabilir, benzersizlik "Eyalet + Şehir adı" ikilisi üzerinde.
CREATE TABLE dbo.Sehirler (
    SehirID     INT           IDENTITY(1,1) NOT NULL,
    EyaletID    TINYINT       NOT NULL,
    SehirAdi    NVARCHAR(100) NOT NULL,
    CONSTRAINT PK_Sehirler           PRIMARY KEY (SehirID),
    CONSTRAINT UQ_Sehirler_EyaletSehir UNIQUE (EyaletID, SehirAdi),
    CONSTRAINT FK_Sehirler_Eyaletler FOREIGN KEY (EyaletID) REFERENCES dbo.Eyaletler (EyaletID)
);

-- Posta kodu (ilk 5 hane) ve harita koordinatı.
-- Burada birincil anahtar posta kodunun kendisi. doğal anahtar
CREATE TABLE dbo.PostaKodlari (
    PostaKodu   CHAR(5)       NOT NULL, /* Üzerinde zaten işlem yapılmayacak char olarak saklanabilir */
    Enlem       DECIMAL(9,6)  NULL,
    Boylam      DECIMAL(9,6)  NULL,
    CONSTRAINT PK_PostaKodlari       PRIMARY KEY (PostaKodu),
    CONSTRAINT CK_PostaKodlari_Enlem  CHECK (Enlem  BETWEEN -90  AND 90),
    CONSTRAINT CK_PostaKodlari_Boylam CHECK (Boylam BETWEEN -180 AND 180)
);
GO


/* B) KİŞİLER: MÜŞTERİLER VE SATICILAR */

CREATE TABLE dbo.Musteriler (
    MusteriID    INT           IDENTITY(1,1) NOT NULL,
    MusteriKodu  CHAR(32)      NOT NULL
                 CONSTRAINT DF_Musteriler_Kodu DEFAULT (LOWER(REPLACE(CONVERT(CHAR(36), NEWID()), '-', ''))),
    SehirID      INT           NOT NULL,
    PostaKodu    CHAR(5)       NOT NULL,
    KayitTarihi  DATETIME2(0)  NOT NULL CONSTRAINT DF_Musteriler_KayitTarihi DEFAULT (SYSDATETIME()), /* Şu anki tarih & saat */
    AktifMi      BIT           NOT NULL CONSTRAINT DF_Musteriler_AktifMi     DEFAULT (1), /* Müşterinin geçmiş siparişleri var */
    CONSTRAINT PK_Musteriler              PRIMARY KEY (MusteriID),
    CONSTRAINT UQ_Musteriler_MusteriKodu  UNIQUE (MusteriKodu),
    CONSTRAINT FK_Musteriler_Sehirler     FOREIGN KEY (SehirID)   REFERENCES dbo.Sehirler (SehirID),
    CONSTRAINT FK_Musteriler_PostaKodlari FOREIGN KEY (PostaKodu) REFERENCES dbo.PostaKodlari (PostaKodu)
);

CREATE TABLE dbo.Saticilar (
    SaticiID       INT           IDENTITY(1,1) NOT NULL,
    SaticiKodu     CHAR(32)      NOT NULL
                   CONSTRAINT DF_Saticilar_Kodu DEFAULT (LOWER(REPLACE(CONVERT(CHAR(36), NEWID()), '-', ''))), 
    /* Rastgele bir kimlik üretiyorum dünyada benzersiz ve bunu metne çeviriyorum. Tire silip küçük harfle başlatıyorum */
    -- Yeni müşteri eklersek diye
    MagazaAdi      NVARCHAR(100) NOT NULL,
    SehirID        INT           NOT NULL,
    PostaKodu      CHAR(5)       NOT NULL,
    KomisyonOrani  DECIMAL(5,2)  NOT NULL CONSTRAINT DF_Saticilar_Komisyon DEFAULT (10.00),  -- yüzde
    KayitTarihi    DATETIME2(0)  NOT NULL CONSTRAINT DF_Saticilar_KayitTarihi DEFAULT (SYSDATETIME()),
    AktifMi        BIT           NOT NULL CONSTRAINT DF_Saticilar_AktifMi DEFAULT (1),
    CONSTRAINT PK_Saticilar              PRIMARY KEY (SaticiID),
    CONSTRAINT UQ_Saticilar_SaticiKodu   UNIQUE (SaticiKodu),
    CONSTRAINT CK_Saticilar_Komisyon     CHECK (KomisyonOrani BETWEEN 0 AND 50),
    CONSTRAINT FK_Saticilar_Sehirler     FOREIGN KEY (SehirID)   REFERENCES dbo.Sehirler (SehirID),
    CONSTRAINT FK_Saticilar_PostaKodlari FOREIGN KEY (PostaKodu) REFERENCES dbo.PostaKodlari (PostaKodu)
);
GO


/* C) ÜRÜN VE STOK */

CREATE TABLE dbo.Kategoriler (
    KategoriID     INT           IDENTITY(1,1) NOT NULL,
    KategoriAdiPT  NVARCHAR(100) NOT NULL,
    KategoriAdiEN  NVARCHAR(100) NULL,
    KategoriAdiTR  NVARCHAR(100) NULL,
    CONSTRAINT PK_Kategoriler    PRIMARY KEY (KategoriID),
    CONSTRAINT UQ_Kategoriler_PT UNIQUE (KategoriAdiPT)
);

-- Ürünün kendisi: fiziksel özellikleri. FİYAT ve STOK burada değil
-- çünkü aynı ürünü farklı satıcılar farklı fiyatla satabiliyor
CREATE TABLE dbo.Urunler (
    UrunID          INT           IDENTITY(1,1) NOT NULL,
    UrunKodu        CHAR(32)      NOT NULL
                    CONSTRAINT DF_Urunler_Kodu DEFAULT (LOWER(REPLACE(CONVERT(CHAR(36), NEWID()), '-', ''))),
    KategoriID      INT           NOT NULL,
    UrunAdi         NVARCHAR(150) NOT NULL,
    AgirlikGr       INT           NULL,
    UzunlukCm       INT           NULL,
    YukseklikCm     INT           NULL,
    GenislikCm      INT           NULL,
    FotografSayisi  TINYINT       NULL,
    EklenmeTarihi   DATETIME2(0)  NOT NULL CONSTRAINT DF_Urunler_EklenmeTarihi DEFAULT (SYSDATETIME()),
    CONSTRAINT PK_Urunler             PRIMARY KEY (UrunID),
    CONSTRAINT UQ_Urunler_UrunKodu    UNIQUE (UrunKodu),
    CONSTRAINT CK_Urunler_Olculer     CHECK (AgirlikGr >= 0 AND UzunlukCm >= 0
                                             AND YukseklikCm >= 0 AND GenislikCm >= 0),
    CONSTRAINT FK_Urunler_Kategoriler FOREIGN KEY (KategoriID) REFERENCES dbo.Kategoriler (KategoriID)
);

-- Bir satıcı çok ürün satar, bir ürün çok satıcıda olabilir
-- = Çoka-Çok (N-N) ilişki. İlişkisel veritabanında N-N için araya bağlantı tablosu konur.
-- Stok ve fiyat burada tutulur
CREATE TABLE dbo.SaticiUrunleri (
    SaticiUrunID  INT           IDENTITY(1,1) NOT NULL,
    SaticiID      INT           NOT NULL,
    UrunID        INT           NOT NULL,
    BirimFiyat    DECIMAL(10,2) NOT NULL,
    StokMiktari   INT           NOT NULL CONSTRAINT DF_SaticiUrunleri_Stok      DEFAULT (0),
    KritikStok    INT           NOT NULL CONSTRAINT DF_SaticiUrunleri_KritikStok DEFAULT (5),
    SatistaMi     BIT           NOT NULL CONSTRAINT DF_SaticiUrunleri_SatistaMi DEFAULT (1),
    SonGuncelleme DATETIME2(0)  NOT NULL CONSTRAINT DF_SaticiUrunleri_SonGuncelleme DEFAULT (SYSDATETIME()),
    CONSTRAINT PK_SaticiUrunleri            PRIMARY KEY (SaticiUrunID),
    CONSTRAINT UQ_SaticiUrunleri_SaticiUrun UNIQUE (SaticiID, UrunID),   -- aynı ilan iki kez açılamaz
    CONSTRAINT CK_SaticiUrunleri_Fiyat      CHECK (BirimFiyat > 0),
    CONSTRAINT CK_SaticiUrunleri_Stok       CHECK (StokMiktari >= 0),     -- stok eksiye düşemez
    CONSTRAINT CK_SaticiUrunleri_KritikStok CHECK (KritikStok >= 0),
    CONSTRAINT FK_SaticiUrunleri_Saticilar  FOREIGN KEY (SaticiID) REFERENCES dbo.Saticilar (SaticiID),
    CONSTRAINT FK_SaticiUrunleri_Urunler    FOREIGN KEY (UrunID)   REFERENCES dbo.Urunler (UrunID)
);

-- Stok hareketinin türü ve YÖNÜ: +1 = stok artar, -1 = stok azalır.
-- Yönü burada tutunca, hareket tablosunda miktar hep pozitif yazılır karışıklık olmaz.
CREATE TABLE dbo.HareketTipleri (
    HareketTipiID  TINYINT      NOT NULL, /* Numaralar kayabileceğinden identity yok */
    TipKodu        VARCHAR(20)  NOT NULL,
    TipAdi         NVARCHAR(50) NOT NULL,
    Yon            SMALLINT     NOT NULL, /* Eksi sayı tutabilsin diye tinyint */
    CONSTRAINT PK_HareketTipleri         PRIMARY KEY (HareketTipiID),
    CONSTRAINT UQ_HareketTipleri_TipKodu UNIQUE (TipKodu),
    CONSTRAINT CK_HareketTipleri_Yon     CHECK (Yon IN (1, -1))
);
GO


/* D) SİPARİŞ */
-- Sipariş durumları (oluşturuldu, onaylandı, kargoda, teslim edildi...).
-- Durum adını her siparişte metin olarak tekrar yazmak yerine küçük bir sözlük tablosu
CREATE TABLE dbo.SiparisDurumlari (
    DurumID    TINYINT      NOT NULL,
    DurumKodu  VARCHAR(20)  NOT NULL,   -- Olist'teki İngilizce kod
    DurumAdi   NVARCHAR(50) NOT NULL,   -- ekranda gösterilecek Türkçe ad
    SiraNo     TINYINT      NOT NULL,   -- sipariş akışındaki sırası
    CONSTRAINT PK_SiparisDurumlari           PRIMARY KEY (DurumID),
    CONSTRAINT UQ_SiparisDurumlari_DurumKodu UNIQUE (DurumKodu)
);

CREATE TABLE dbo.Siparisler (
    SiparisID            INT           IDENTITY(1,1) NOT NULL,
    SiparisKodu          CHAR(32)      NOT NULL
                         CONSTRAINT DF_Siparisler_Kodu DEFAULT (LOWER(REPLACE(CONVERT(CHAR(36), NEWID()), '-', ''))),
    MusteriID            INT           NOT NULL,
    DurumID              TINYINT       NOT NULL CONSTRAINT DF_Siparisler_Durum DEFAULT (1),
    SiparisTarihi        DATETIME2(0)  NOT NULL CONSTRAINT DF_Siparisler_Tarih DEFAULT (SYSDATETIME()),
    OnayTarihi           DATETIME2(0)  NULL,
    KargoTarihi          DATETIME2(0)  NULL,
    TeslimTarihi         DATETIME2(0)  NULL,
    TahminiTeslimTarihi  DATE          NULL,
    -- HESAPLANAN SÜTUN değeri biz yazmayız, SQL Server diğer sütunlardan hesaplar. Pozitifse sipariş gecikmiş.
    GecikmeGun AS (DATEDIFF(DAY, TahminiTeslimTarihi, TeslimTarihi)),
    CONSTRAINT PK_Siparisler                  PRIMARY KEY (SiparisID),
    CONSTRAINT UQ_Siparisler_SiparisKodu      UNIQUE (SiparisKodu),
    CONSTRAINT FK_Siparisler_Musteriler       FOREIGN KEY (MusteriID) REFERENCES dbo.Musteriler (MusteriID),
    CONSTRAINT FK_Siparisler_SiparisDurumlari FOREIGN KEY (DurumID)   REFERENCES dbo.SiparisDurumlari (DurumID)
);

-- Siparişin içindeki ürün satırları. (sepetimdeki ürünler)
-- Fiyat burada da var çünkü SaticiUrunleri'ndeki fiyat ileride değişebilir.
-- Siparişte "satış anındaki" fiyatı saklamamız gerekir. yoksa geçmiş faturalar değişmiş olur.
CREATE TABLE dbo.SiparisKalemleri (
    SiparisID       INT           NOT NULL,
    KalemNo         SMALLINT      NOT NULL,
    SaticiUrunID    INT           NOT NULL,
    Adet            SMALLINT      NOT NULL CONSTRAINT DF_SiparisKalemleri_Adet  DEFAULT (1),
    BirimFiyat      DECIMAL(10,2) NOT NULL,
    KargoUcreti     DECIMAL(10,2) NOT NULL CONSTRAINT DF_SiparisKalemleri_Kargo DEFAULT (0),
    SonKargoTarihi  DATETIME2(0)  NULL,
    AraToplam AS (Adet * BirimFiyat) PERSISTED,   -- hesaplanan ve diskte saklanan sütun
    CONSTRAINT PK_SiparisKalemleri                PRIMARY KEY (SiparisID, KalemNo),
    CONSTRAINT CK_SiparisKalemleri_Adet           CHECK (Adet > 0),
    CONSTRAINT CK_SiparisKalemleri_Fiyat          CHECK (BirimFiyat >= 0), /* Belki promosyon var */
    CONSTRAINT CK_SiparisKalemleri_Kargo          CHECK (KargoUcreti >= 0),
    CONSTRAINT FK_SiparisKalemleri_Siparisler     FOREIGN KEY (SiparisID)    REFERENCES dbo.Siparisler (SiparisID),
    CONSTRAINT FK_SiparisKalemleri_SaticiUrunleri FOREIGN KEY (SaticiUrunID) REFERENCES dbo.SaticiUrunleri (SaticiUrunID)
);

-- Siparisler tablosu sadece şu anki durumu bilir. Geçmişi bu tablo tutar.
-- Aynı tabloya (SiparisDurumlari) İKİ ayrı yabancı anahtar var: eski ve yeni durum.
CREATE TABLE dbo.SiparisDurumGecmisi (
    GecmisID       INT           IDENTITY(1,1) NOT NULL,
    SiparisID      INT           NOT NULL,
    EskiDurumID    TINYINT       NULL,          -- ilk kayıtta önceki durum yok
    YeniDurumID    TINYINT       NOT NULL,
    DegisimTarihi  DATETIME2(0)  NOT NULL CONSTRAINT DF_SiparisDurumGecmisi_Tarih DEFAULT (SYSDATETIME()),
    Aciklama       NVARCHAR(200) NULL,
    CONSTRAINT PK_SiparisDurumGecmisi            PRIMARY KEY (GecmisID),
    CONSTRAINT FK_SiparisDurumGecmisi_Siparisler FOREIGN KEY (SiparisID)   REFERENCES dbo.Siparisler (SiparisID),
    CONSTRAINT FK_SiparisDurumGecmisi_EskiDurum  FOREIGN KEY (EskiDurumID) REFERENCES dbo.SiparisDurumlari (DurumID),
    CONSTRAINT FK_SiparisDurumGecmisi_YeniDurum  FOREIGN KEY (YeniDurumID) REFERENCES dbo.SiparisDurumlari (DurumID)
);
GO


/* E) ÖDEME VE YORUM */

CREATE TABLE dbo.OdemeTipleri (
    OdemeTipiID  TINYINT      NOT NULL,
    TipKodu      VARCHAR(20)  NOT NULL,
    TipAdi       NVARCHAR(50) NOT NULL,
    CONSTRAINT PK_OdemeTipleri         PRIMARY KEY (OdemeTipiID),
    CONSTRAINT UQ_OdemeTipleri_TipKodu UNIQUE (TipKodu)
);

-- Bir sipariş birden fazla ödemeyle ödenebilir
-- (ör. bir kısmı hediye çeki, kalanı kredi kartı). SiraNo bunu ayırır.
CREATE TABLE dbo.Odemeler (
    OdemeID       INT           IDENTITY(1,1) NOT NULL,
    SiparisID     INT           NOT NULL,
    SiraNo        TINYINT       NOT NULL,
    OdemeTipiID   TINYINT       NOT NULL,
    TaksitSayisi  TINYINT       NOT NULL CONSTRAINT DF_Odemeler_Taksit DEFAULT (1),
    Tutar         DECIMAL(10,2) NOT NULL,
    CONSTRAINT PK_Odemeler              PRIMARY KEY (OdemeID),
    CONSTRAINT UQ_Odemeler_SiparisSira  UNIQUE (SiparisID, SiraNo),
    CONSTRAINT CK_Odemeler_Tutar        CHECK (Tutar >= 0),
    CONSTRAINT FK_Odemeler_Siparisler   FOREIGN KEY (SiparisID)   REFERENCES dbo.Siparisler (SiparisID),
    CONSTRAINT FK_Odemeler_OdemeTipleri FOREIGN KEY (OdemeTipiID) REFERENCES dbo.OdemeTipleri (OdemeTipiID)
);

-- Müşteri değerlendirmeleri.
CREATE TABLE dbo.Yorumlar (
    YorumID          INT            IDENTITY(1,1) NOT NULL,
    YorumKodu        CHAR(32)       NOT NULL,
    SiparisID        INT            NOT NULL,
    Puan             TINYINT        NOT NULL,
    Baslik           NVARCHAR(100)  NULL,
    YorumMetni       NVARCHAR(1000) NULL,
    OlusturmaTarihi  DATETIME2(0)   NOT NULL CONSTRAINT DF_Yorumlar_Tarih DEFAULT (SYSDATETIME()),
    CevapTarihi      DATETIME2(0)   NULL,
    CONSTRAINT PK_Yorumlar            PRIMARY KEY (YorumID),
    CONSTRAINT CK_Yorumlar_Puan       CHECK (Puan BETWEEN 1 AND 5),
    CONSTRAINT FK_Yorumlar_Siparisler FOREIGN KEY (SiparisID) REFERENCES dbo.Siparisler (SiparisID)
);
GO


/* C') STOK HAREKETLERİ  (Siparisler tablosu oluştuktan sonra kurulmalı,
   çünkü SiparisID'ye bağlanıyor.)
   Her stok değişimi buraya bir satır olarak düşer. Önceki ve sonraki stok da yazılır. */
CREATE TABLE dbo.StokHareketleri (
    HareketID      BIGINT        IDENTITY(1,1) NOT NULL,
    SaticiUrunID   INT           NOT NULL,
    HareketTipiID  TINYINT       NOT NULL,
    Miktar         INT           NOT NULL,      -- hep pozitif. Yönü HareketTipleri.Yon söyler
    OncekiStok     INT           NOT NULL,
    SonrakiStok    INT           NOT NULL,
    SiparisID      INT           NULL,          -- satış/iade ise hangi sipariş
    HareketTarihi  DATETIME2(0)  NOT NULL CONSTRAINT DF_StokHareketleri_Tarih    DEFAULT (SYSDATETIME()),
    /* o anda SQL Server'a kimin bağlı olduğunu (oturum adını) verir */
    Kullanici      NVARCHAR(128) NOT NULL CONSTRAINT DF_StokHareketleri_Kullanici DEFAULT (SUSER_SNAME()),
    Aciklama       NVARCHAR(200) NULL,
    CONSTRAINT PK_StokHareketleri                PRIMARY KEY (HareketID),
    CONSTRAINT CK_StokHareketleri_Miktar         CHECK (Miktar > 0),
    CONSTRAINT CK_StokHareketleri_SonrakiStok    CHECK (SonrakiStok >= 0),
    CONSTRAINT FK_StokHareketleri_SaticiUrunleri FOREIGN KEY (SaticiUrunID)  REFERENCES dbo.SaticiUrunleri (SaticiUrunID),
    CONSTRAINT FK_StokHareketleri_HareketTipleri FOREIGN KEY (HareketTipiID) REFERENCES dbo.HareketTipleri (HareketTipiID),
    CONSTRAINT FK_StokHareketleri_Siparisler     FOREIGN KEY (SiparisID)     REFERENCES dbo.Siparisler (SiparisID)
);
GO


/* F) DENETİM KAYDI
   Önemli tablolarda bir değer değişince (ör. fiyat 100 -> 120) trigger'lar
   buraya "kim, ne zaman, neyi, neyden neye değiştirdi" yazacak. */
CREATE TABLE dbo.DegisiklikLog (
    LogID        BIGINT         IDENTITY(1,1) NOT NULL,
    TabloAdi     SYSNAME        NOT NULL,
    KayitID      INT            NOT NULL,
    IslemTipi    VARCHAR(10)    NOT NULL,
    SutunAdi     SYSNAME        NULL, -- SQL Server'ın tablo ve sütun adları için hazır tipi.
    EskiDeger    NVARCHAR(4000) NULL,
    YeniDeger    NVARCHAR(4000) NULL, -- Yeni eklenenen değerin eski değeri olmayabilir vs 
    Kullanici    NVARCHAR(128)  NOT NULL CONSTRAINT DF_DegisiklikLog_Kullanici DEFAULT (SUSER_SNAME()),
    IslemTarihi  DATETIME2(0)   NOT NULL CONSTRAINT DF_DegisiklikLog_Tarih     DEFAULT (SYSDATETIME()),
    CONSTRAINT PK_DegisiklikLog        PRIMARY KEY (LogID),
    CONSTRAINT CK_DegisiklikLog_Islem  CHECK (IslemTipi IN ('INSERT', 'UPDATE', 'DELETE'))
);
GO

PRINT N'19 tablo başarıyla oluşturuldu.';
