USE ETicaretDB;
GO
SET NOCOUNT ON;
GO

DROP INDEX IF EXISTS IX_StokHareketleri_SaticiUrun_Tarih ON dbo.StokHareketleri;
DROP INDEX IF EXISTS IX_Siparisler_MusteriID            ON dbo.Siparisler;
DROP INDEX IF EXISTS IX_Siparisler_Durum_Tarih          ON dbo.Siparisler;
DROP INDEX IF EXISTS IX_Siparisler_AcikSiparisler       ON dbo.Siparisler;
DROP INDEX IF EXISTS IX_SiparisKalemleri_SaticiUrunID   ON dbo.SiparisKalemleri;
DROP INDEX IF EXISTS IX_SaticiUrunleri_UrunID           ON dbo.SaticiUrunleri;
DROP INDEX IF EXISTS IX_SaticiUrunleri_Stok             ON dbo.SaticiUrunleri;
DROP INDEX IF EXISTS IX_Urunler_KategoriID              ON dbo.Urunler;
DROP INDEX IF EXISTS IX_Yorumlar_SiparisID              ON dbo.Yorumlar;
DROP INDEX IF EXISTS IX_SiparisDurumGecmisi_SiparisID   ON dbo.SiparisDurumGecmisi;
DROP INDEX IF EXISTS IX_Musteriler_SehirID              ON dbo.Musteriler;
DROP INDEX IF EXISTS IX_Saticilar_SehirID               ON dbo.Saticilar;
GO

PRINT N'================ ÖNCE (INDEX YOK) ================';
SET STATISTICS IO ON;

PRINT N'--- Sorgu 1: 27 numaralı ilanın stok geçmişi';
SELECT * FROM dbo.StokHareketleri WHERE SaticiUrunID = 27;

PRINT N'--- Sorgu 2: 1 numaralı müşterinin siparişleri';
SELECT * FROM dbo.Siparisler WHERE MusteriID = 1;

PRINT N'--- Sorgu 3: 27 numaralı ilanın kaç adet satıldığı';
SELECT SUM(Adet) AS ToplamSatis FROM dbo.SiparisKalemleri WHERE SaticiUrunID = 27;

SET STATISTICS IO OFF;
GO

/* INDEX'LERİ OLUŞTUR
   NONCLUSTERED = tablodan ayrı duran dizin (bir tabloda çok sayıda olabilir).
   INCLUDE(...)  = dizine ek sütun kopyala. sorgu tabloya hiç gitmeden
                   cevabı dizinden alabilsin ("covering index").
   WHERE ...     = FİLTRELİ index: sadece koşula uyan satırları dizinler.*/

-- Stok geçmişi ekranı: "bu ilanın hareketleri, tarih sırasıyla"
CREATE NONCLUSTERED INDEX IX_StokHareketleri_SaticiUrun_Tarih
    ON dbo.StokHareketleri (SaticiUrunID, HareketTarihi);

-- Müşterinin siparişleri
CREATE NONCLUSTERED INDEX IX_Siparisler_MusteriID
    ON dbo.Siparisler (MusteriID);

-- Duruma ve tarihe göre raporlar (aylık satış, iptal edilenler...)
CREATE NONCLUSTERED INDEX IX_Siparisler_Durum_Tarih
    ON dbo.Siparisler (DurumID, SiparisTarihi);

-- FİLTRELİ index: sadece henüz tamamlanmamış (açık) siparişler.
-- 99 bin siparişin çoğu teslim edilmiş; açık olanlar ~1.700 tane.
-- Küçük ve hızlı bir dizin: "kargolanmayı bekleyen siparişler" ekranı için.
CREATE NONCLUSTERED INDEX IX_Siparisler_AcikSiparisler
    ON dbo.Siparisler (SiparisTarihi)
    INCLUDE (MusteriID, DurumID)
    WHERE DurumID IN (1, 2, 3, 4, 5);

-- Satıcı/ilan bazlı satış raporları (en çok kullanılan JOIN)
CREATE NONCLUSTERED INDEX IX_SiparisKalemleri_SaticiUrunID
    ON dbo.SiparisKalemleri (SaticiUrunID)
    INCLUDE (Adet, BirimFiyat, KargoUcreti);

-- Ürünü satan satıcıları bulmak (SaticiID tarafı zaten UNIQUE kısıtıyla dizinli)
CREATE NONCLUSTERED INDEX IX_SaticiUrunleri_UrunID
    ON dbo.SaticiUrunleri (UrunID);

-- Kritik stok listesi
CREATE NONCLUSTERED INDEX IX_SaticiUrunleri_Stok
    ON dbo.SaticiUrunleri (StokMiktari)
    INCLUDE (KritikStok, SaticiID, UrunID, BirimFiyat, SatistaMi);

-- Diğer sık kullanılan FK sütunları
CREATE NONCLUSTERED INDEX IX_Urunler_KategoriID            ON dbo.Urunler (KategoriID);
CREATE NONCLUSTERED INDEX IX_Yorumlar_SiparisID            ON dbo.Yorumlar (SiparisID) INCLUDE (Puan);
CREATE NONCLUSTERED INDEX IX_SiparisDurumGecmisi_SiparisID ON dbo.SiparisDurumGecmisi (SiparisID);
CREATE NONCLUSTERED INDEX IX_Musteriler_SehirID            ON dbo.Musteriler (SehirID);
CREATE NONCLUSTERED INDEX IX_Saticilar_SehirID             ON dbo.Saticilar (SehirID);
GO

/* aynı sorgular, index'li */
PRINT N'';
PRINT N'================ SONRA (INDEX VAR) ================';
SET STATISTICS IO ON;

PRINT N'--- Sorgu 1: 27 numaralı ilanın stok geçmişi';
SELECT * FROM dbo.StokHareketleri WHERE SaticiUrunID = 27;

PRINT N'--- Sorgu 2: 1 numaralı müşterinin siparişleri';
SELECT * FROM dbo.Siparisler WHERE MusteriID = 1;

PRINT N'--- Sorgu 3: 27 numaralı ilanın kaç adet satıldığı';
SELECT SUM(Adet) AS ToplamSatis FROM dbo.SiparisKalemleri WHERE SaticiUrunID = 27;

SET STATISTICS IO OFF;
GO

/* Veritabanındaki tüm index'lerin listesi */
SELECT OBJECT_NAME(i.object_id) AS Tablo,
       i.name                   AS IndexAdi,
       i.type_desc              AS Tur,
       i.is_primary_key         AS PK_mi,
       i.is_unique              AS Tekil_mi,
       i.has_filter             AS Filtreli_mi
FROM sys.indexes AS i
JOIN sys.tables  AS t ON t.object_id = i.object_id
WHERE SCHEMA_NAME(t.schema_id) = 'dbo' AND i.name IS NOT NULL
ORDER BY Tablo, i.index_id;
GO
