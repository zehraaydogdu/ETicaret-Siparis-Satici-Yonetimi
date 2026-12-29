/* inserted -> yeni eklenen / güncellemeden SONRAKİ satırlar
   deleted  -> silinen     / güncellemeden ÖNCEKİ satırlar
   UPDATE'te ikisi de dolu olur: eski değer deleted'da, yeni değer inserted'da.

   İKİ TÜR TRIGGER:
     AFTER      -> işlem yapıldıktan SONRA çalışır (stok düş, log yaz)
     INSTEAD OF -> işlemin YERİNE çalışır (silmeyi engelle)

   Hata durumunda THROW kullanırız: hata mesajı verir ve tüm işlemi
   GERİ ALIR (rollback). Yani yarım iş kalmaz.

     1) trg_SiparisKalemleri_StokDus      : satışta stok düşer (+ yetersiz stok kontrolü)
     2) trg_Siparisler_DurumTakibi        : durum değişimi geçmişe yazılır, iptalde stok geri gelir
     3) trg_SaticiUrunleri_DegisiklikLog  : fiyat / kritik stok / satış durumu değişince log
     4) trg_Saticilar_DegisiklikLog       : komisyon / aktiflik değişince log
     5) trg_Siparisler_SilmeEngeli        : sipariş silinemez (iptal edilmeli)
     6) trg_StokHareketleri_Kilit         : stok hareket kayıtları değiştirilemez */

USE ETicaretDB;
GO

/* SATIŞTA STOK DÜŞME */
CREATE OR ALTER TRIGGER dbo.trg_SiparisKalemleri_StokDus
ON dbo.SiparisKalemleri
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    -- Satışta olmayan ilan kontrolü
    IF EXISTS (SELECT 1
               FROM inserted AS i -- SQL Server'ın trigger'a verdiği geçici tablo.
               JOIN dbo.SaticiUrunleri AS su ON su.SaticiUrunID = i.SaticiUrunID
               WHERE su.SatistaMi = 0)
        THROW 50002, N'Satışta olmayan bir ürün siparişe eklenemez.', 1;

    -- Yapılacak hareketleri önce bir tablo değişkeninde hesaplıyoruz
    DECLARE @Hareket TABLE (SaticiUrunID INT, SiparisID INT, Miktar INT,
                            OncekiStok INT, SonrakiStok INT);

    INSERT INTO @Hareket (SaticiUrunID, SiparisID, Miktar, OncekiStok, SonrakiStok)
    SELECT g.SaticiUrunID,
           g.SiparisID,
           g.Adet,
           su.StokMiktari - (g.Kumulatif - g.Adet),
           su.StokMiktari -  g.Kumulatif
    FROM (SELECT SaticiUrunID, SiparisID, SUM(Adet) AS Adet,
                 SUM(SUM(Adet)) OVER (PARTITION BY SaticiUrunID ORDER BY SiparisID
                                      ROWS UNBOUNDED PRECEDING) AS Kumulatif
          FROM inserted
          GROUP BY SaticiUrunID, SiparisID) AS g
    JOIN dbo.SaticiUrunleri AS su ON su.SaticiUrunID = g.SaticiUrunID;

    -- Yetersiz stok kontrolü
    IF EXISTS (SELECT 1 FROM @Hareket WHERE SonrakiStok < 0)
    BEGIN
        DECLARE @Mesaj NVARCHAR(400);
        SELECT TOP 1 @Mesaj = CONCAT(N'Yetersiz stok! "', u.UrunAdi, N'" (ilan ', h.SaticiUrunID,
                                     N') için stokta ', h.OncekiStok, N' adet var, ',
                                     h.Miktar, N' adet istendi. Sipariş kaydedilmedi.')
        FROM @Hareket AS h
        JOIN dbo.SaticiUrunleri AS su ON su.SaticiUrunID = h.SaticiUrunID
        JOIN dbo.Urunler        AS u  ON u.UrunID        = su.UrunID
        WHERE h.SonrakiStok < 0;

        THROW 50001, @Mesaj, 1;     -- hata + otomatik geri alma
    END;

    -- Stoğu düş
    UPDATE su
    SET su.StokMiktari   = su.StokMiktari - t.Toplam,
        su.SonGuncelleme = SYSDATETIME()
    FROM dbo.SaticiUrunleri AS su
    JOIN (SELECT SaticiUrunID, SUM(Miktar) AS Toplam
          FROM @Hareket GROUP BY SaticiUrunID) AS t ON t.SaticiUrunID = su.SaticiUrunID;

    -- d) Hareketi kaydet (2 = SATIS)
    INSERT INTO dbo.StokHareketleri (SaticiUrunID, HareketTipiID, Miktar, OncekiStok,
                                     SonrakiStok, SiparisID, Aciklama)
    SELECT SaticiUrunID, 2, Miktar, OncekiStok, SonrakiStok, SiparisID,
           N'Sipariş ile satış (otomatik - trigger)'
    FROM @Hareket;
END;
GO

/* SİPARİŞ DURUM TAKİBİ */
CREATE OR ALTER TRIGGER dbo.trg_Siparisler_DurumTakibi
ON dbo.Siparisler
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    -- Durum geçmişi
    INSERT INTO dbo.SiparisDurumGecmisi (SiparisID, EskiDurumID, YeniDurumID, Aciklama)
    SELECT i.SiparisID,
           d.DurumID,
           i.DurumID,
           CASE WHEN d.SiparisID IS NULL THEN N'Sipariş oluşturuldu'
                ELSE N'Durum güncellendi' END
    FROM inserted AS i
    LEFT JOIN deleted AS d ON d.SiparisID = i.SiparisID
    WHERE d.SiparisID IS NULL                 -- yeni sipariş
       OR d.DurumID <> i.DurumID;             -- durumu değişmiş sipariş

    -- İptal edilen siparişlerin ürünlerini stoğa geri ekle
    DECLARE @Iade TABLE (SaticiUrunID INT, SiparisID INT, Miktar INT,
                         OncekiStok INT, SonrakiStok INT);

    INSERT INTO @Iade (SaticiUrunID, SiparisID, Miktar, OncekiStok, SonrakiStok)
    SELECT g.SaticiUrunID,
           g.SiparisID,
           g.Adet,
           su.StokMiktari + (g.Kumulatif - g.Adet),
           su.StokMiktari +  g.Kumulatif
    FROM (SELECT k.SaticiUrunID, k.SiparisID, SUM(k.Adet) AS Adet,
                 SUM(SUM(k.Adet)) OVER (PARTITION BY k.SaticiUrunID ORDER BY k.SiparisID
                                        ROWS UNBOUNDED PRECEDING) AS Kumulatif
          FROM inserted AS i
          JOIN deleted  AS d ON d.SiparisID = i.SiparisID
          JOIN dbo.SiparisKalemleri AS k ON k.SiparisID = i.SiparisID
          WHERE i.DurumID IN (7, 8)           -- yeni durum: stokta yok / iptal
            AND d.DurumID NOT IN (7, 8)       -- eski durum: iptal değildi
          GROUP BY k.SaticiUrunID, k.SiparisID) AS g
    JOIN dbo.SaticiUrunleri AS su ON su.SaticiUrunID = g.SaticiUrunID;

    IF EXISTS (SELECT 1 FROM @Iade)
    BEGIN
        UPDATE su
        SET su.StokMiktari   = su.StokMiktari + t.Toplam,
            su.SonGuncelleme = SYSDATETIME()
        FROM dbo.SaticiUrunleri AS su
        JOIN (SELECT SaticiUrunID, SUM(Miktar) AS Toplam
              FROM @Iade GROUP BY SaticiUrunID) AS t ON t.SaticiUrunID = su.SaticiUrunID;

        -- 3 = IPTAL_IADE
        INSERT INTO dbo.StokHareketleri (SaticiUrunID, HareketTipiID, Miktar, OncekiStok,
                                         SonrakiStok, SiparisID, Aciklama)
        SELECT SaticiUrunID, 3, Miktar, OncekiStok, SonrakiStok, SiparisID,
               N'Sipariş iptal edildi, ürün stoğa döndü (otomatik - trigger)'
        FROM @Iade;
    END;
END;
GO

/* İLAN DEĞİŞİKLİK KAYDI */
CREATE OR ALTER TRIGGER dbo.trg_SaticiUrunleri_DegisiklikLog
ON dbo.SaticiUrunleri
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO dbo.DegisiklikLog (TabloAdi, KayitID, IslemTipi, SutunAdi, EskiDeger, YeniDeger)
    SELECT 'SaticiUrunleri', i.SaticiUrunID, 'UPDATE', 'BirimFiyat',
           CAST(d.BirimFiyat AS NVARCHAR(50)), CAST(i.BirimFiyat AS NVARCHAR(50))
    FROM inserted AS i JOIN deleted AS d ON d.SaticiUrunID = i.SaticiUrunID
    WHERE i.BirimFiyat <> d.BirimFiyat

    UNION ALL
    SELECT 'SaticiUrunleri', i.SaticiUrunID, 'UPDATE', 'KritikStok',
           CAST(d.KritikStok AS NVARCHAR(50)), CAST(i.KritikStok AS NVARCHAR(50))
    FROM inserted AS i JOIN deleted AS d ON d.SaticiUrunID = i.SaticiUrunID
    WHERE i.KritikStok <> d.KritikStok

    UNION ALL
    SELECT 'SaticiUrunleri', i.SaticiUrunID, 'UPDATE', 'SatistaMi',
           CAST(d.SatistaMi AS NVARCHAR(50)), CAST(i.SatistaMi AS NVARCHAR(50))
    FROM inserted AS i JOIN deleted AS d ON d.SaticiUrunID = i.SaticiUrunID
    WHERE i.SatistaMi <> d.SatistaMi;
END;
GO

/* SATICI DEĞİŞİKLİK KAYDI */
CREATE OR ALTER TRIGGER dbo.trg_Saticilar_DegisiklikLog
ON dbo.Saticilar
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO dbo.DegisiklikLog (TabloAdi, KayitID, IslemTipi, SutunAdi, EskiDeger, YeniDeger)
    SELECT 'Saticilar', i.SaticiID, 'UPDATE', 'KomisyonOrani',
           CAST(d.KomisyonOrani AS NVARCHAR(50)), CAST(i.KomisyonOrani AS NVARCHAR(50))
    FROM inserted AS i JOIN deleted AS d ON d.SaticiID = i.SaticiID
    WHERE i.KomisyonOrani <> d.KomisyonOrani

    UNION ALL
    SELECT 'Saticilar', i.SaticiID, 'UPDATE', 'AktifMi',
           CAST(d.AktifMi AS NVARCHAR(50)), CAST(i.AktifMi AS NVARCHAR(50))
    FROM inserted AS i JOIN deleted AS d ON d.SaticiID = i.SaticiID
    WHERE i.AktifMi <> d.AktifMi;
END;
GO

/* SİPARİŞ SİLME ENGELİ */
CREATE OR ALTER TRIGGER dbo.trg_Siparisler_SilmeEngeli
ON dbo.Siparisler
INSTEAD OF DELETE
AS
BEGIN
    SET NOCOUNT ON;
    THROW 50010, N'Siparişler silinemez! Bunun yerine siparişi iptal edin: EXEC sp_SiparisIptal @SiparisID = ...', 1;
END;
GO

/* STOK HAREKETLERİ KİLİDİ */
CREATE OR ALTER TRIGGER dbo.trg_StokHareketleri_Kilit
ON dbo.StokHareketleri
INSTEAD OF UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    THROW 50011, N'Stok hareket kayıtları değiştirilemez veya silinemez! Düzeltme için: EXEC sp_StokSayimDuzelt ...', 1;
END;
GO

PRINT N'6 trigger oluşturuldu.';
