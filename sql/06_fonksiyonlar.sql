/* SKALER fonk -> TEK bir değer döndürür.
   TABLO DÖNDÜREN fonk -> bir TABLO döndürür. */

USE ETicaretDB;
GO

/* fn_StokDurumu
   Stok miktarına bakıp metin döndürür: 'Tükendi' / 'Kritik' / 'Yeterli' */
CREATE OR ALTER FUNCTION dbo.fn_StokDurumu (@Stok INT, @KritikStok INT)
RETURNS NVARCHAR(10)
AS
BEGIN
    RETURN CASE
               WHEN @Stok = 0            THEN N'Tükendi'
               WHEN @Stok <= @KritikStok THEN N'Kritik'
               ELSE                           N'Yeterli'
           END;
END;
GO

/* fn_SiparisToplami
   Bir siparişin toplam tutarı = ürünlerin ara toplamı + kargo ücretleri */
CREATE OR ALTER FUNCTION dbo.fn_SiparisToplami (@SiparisID INT)
RETURNS DECIMAL(12,2)
AS
BEGIN
    DECLARE @Toplam DECIMAL(12,2);

    SELECT @Toplam = SUM(AraToplam + KargoUcreti)
    FROM dbo.SiparisKalemleri
    WHERE SiparisID = @SiparisID;

    RETURN ISNULL(@Toplam, 0);
END;
GO

/* fn_SaticiCirosu
   Bir satıcının iki tarih arasındaki cirosu (iptal edilenler hariç) */
CREATE OR ALTER FUNCTION dbo.fn_SaticiCirosu (@SaticiID INT, @Baslangic DATE, @Bitis DATE)
RETURNS DECIMAL(14,2)
AS
BEGIN
    DECLARE @Ciro DECIMAL(14,2);

    SELECT @Ciro = SUM(k.AraToplam)
    FROM dbo.SiparisKalemleri AS k
    JOIN dbo.SaticiUrunleri   AS su ON su.SaticiUrunID = k.SaticiUrunID
    JOIN dbo.Siparisler       AS s  ON s.SiparisID     = k.SiparisID
    WHERE su.SaticiID = @SaticiID
      AND s.DurumID NOT IN (7, 8)                       -- stokta yok / iptal hariç
      AND s.SiparisTarihi >= @Baslangic
      AND s.SiparisTarihi <  DATEADD(DAY, 1, @Bitis);

    RETURN ISNULL(@Ciro, 0);
END;
GO

/* fn_SaticininUrunleri  (tablo döndüren)
   Bir satıcının tüm ilanları: ürün, kategori, fiyat, stok, stok durumu */
CREATE OR ALTER FUNCTION dbo.fn_SaticininUrunleri (@SaticiID INT)
RETURNS TABLE
AS
RETURN
(
    SELECT su.SaticiUrunID,
           u.UrunAdi,
           k.KategoriAdiTR AS Kategori,
           su.BirimFiyat,
           su.StokMiktari,
           su.KritikStok,
           dbo.fn_StokDurumu(su.StokMiktari, su.KritikStok) AS StokDurumu
    FROM dbo.SaticiUrunleri AS su
    JOIN dbo.Urunler        AS u ON u.UrunID     = su.UrunID
    JOIN dbo.Kategoriler    AS k ON k.KategoriID = u.KategoriID
    WHERE su.SaticiID = @SaticiID
);
GO

/* fn_StokGecmisi  (tablo döndüren)
   Bir ilanın tüm stok hareketleri */
CREATE OR ALTER FUNCTION dbo.fn_StokGecmisi (@SaticiUrunID INT)
RETURNS TABLE
AS
RETURN
(
    SELECT h.HareketID,
           h.HareketTarihi,
           t.TipAdi                         AS HareketTipi,
           CASE WHEN t.Yon = 1 THEN '+' ELSE '-' END AS Yon,
           h.Miktar,
           h.OncekiStok,
           h.SonrakiStok,
           h.SiparisID,
           h.Kullanici,
           h.Aciklama
    FROM dbo.StokHareketleri AS h
    JOIN dbo.HareketTipleri  AS t ON t.HareketTipiID = h.HareketTipiID
    WHERE h.SaticiUrunID = @SaticiUrunID
);
GO

/* fn_SiparisDetayi  (tablo döndüren)
   Bir siparişin içindeki ürünler: hangi satıcıdan, kaç adet, kaç para */
CREATE OR ALTER FUNCTION dbo.fn_SiparisDetayi (@SiparisID INT)
RETURNS TABLE
AS
RETURN
(
    SELECT k.KalemNo,
           u.UrunAdi,
           st.MagazaAdi,
           k.Adet,
           k.BirimFiyat,
           k.AraToplam,
           k.KargoUcreti
    FROM dbo.SiparisKalemleri AS k
    JOIN dbo.SaticiUrunleri   AS su ON su.SaticiUrunID = k.SaticiUrunID
    JOIN dbo.Urunler          AS u  ON u.UrunID        = su.UrunID
    JOIN dbo.Saticilar        AS st ON st.SaticiID     = su.SaticiID
    WHERE k.SiparisID = @SiparisID
);
GO

PRINT N'6 fonksiyon oluşturuldu.';
