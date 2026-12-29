/* Biri başarısız olursa (ör. stok yetmezse) diğer ikisi de yazılmamalı.
       BEGIN TRANSACTION  -> "buradan itibaren hepsi ya da hiçbiri"
       COMMIT             -> hepsi başarılı, kalıcı yap
       ROLLBACK           -> hata oldu, hepsini geri al
   TRY...CATCH: TRY bloğunda hata olursa CATCH bloğuna atlanır.
   Buna ACID'deki "A" yani Atomicity (bölünmezlik) denir.

     1) sp_SiparisOlustur       : yeni sipariş (sipariş + kalem + ödeme)
     2) sp_SiparisDurumGuncelle : siparişi bir sonraki aşamaya taşı
     3) sp_SiparisIptal         : siparişi iptal et (stok trigger ile geri gelir)
     4) sp_StokEkle             : satıcı stoğa ürün ekler
     5) sp_StokSayimDuzelt      : sayım farkını düzelt (fire, kayıp, fazla)
     6) sp_FiyatGuncelle        : ilan fiyatını değiştir (trigger log yazar) */

USE ETicaretDB;
GO

/* sp_SiparisOlustur
   Stok yetmezse trigger hata verir, 
   CATCH bloğu tüm siparişi geri alır.
   SCOPE_IDENTITY(): az önce eklediğimiz siparişin otomatik verilen SiparisID'si. */
CREATE OR ALTER PROCEDURE dbo.sp_SiparisOlustur
    @MusteriID     INT,
    @SaticiUrunID  INT,
    @Adet          SMALLINT      = 1,
    @OdemeTipiID   TINYINT       = 1,       -- 1 = Kredi Kartı
    @TaksitSayisi  TINYINT       = 1,
    @KargoUcreti   DECIMAL(10,2) = 15.00
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;      -- hata olursa transaction'ı kesin geri al

    DECLARE @SiparisID INT, @Fiyat DECIMAL(10,2);

    BEGIN TRY
        -- Kontroller
        IF NOT EXISTS (SELECT 1 FROM dbo.Musteriler WHERE MusteriID = @MusteriID AND AktifMi = 1)
            THROW 50020, N'Müşteri bulunamadı veya aktif değil.', 1;

        IF @Adet <= 0
            THROW 50021, N'Adet en az 1 olmalı.', 1;

        SELECT @Fiyat = BirimFiyat FROM dbo.SaticiUrunleri WHERE SaticiUrunID = @SaticiUrunID;
        IF @Fiyat IS NULL
            THROW 50022, N'İlan (SaticiUrunID) bulunamadı.', 1;

        BEGIN TRANSACTION;

            -- 1. Sipariş başlığı (trigger: durum geçmişine "Oluşturuldu" yazar)
            INSERT INTO dbo.Siparisler (MusteriID, DurumID, SiparisTarihi, TahminiTeslimTarihi)
            VALUES (@MusteriID, 1, SYSDATETIME(), DATEADD(DAY, 10, CAST(SYSDATETIME() AS DATE)));

            SET @SiparisID = SCOPE_IDENTITY();

            -- 2. Sipariş kalemi (trigger: stok kontrolü + stok düşme + hareket kaydı)
            INSERT INTO dbo.SiparisKalemleri (SiparisID, KalemNo, SaticiUrunID, Adet, BirimFiyat,
                                              KargoUcreti, SonKargoTarihi)
            VALUES (@SiparisID, 1, @SaticiUrunID, @Adet, @Fiyat,
                    @KargoUcreti, DATEADD(DAY, 3, SYSDATETIME()));

            -- 3. Ödeme
            INSERT INTO dbo.Odemeler (SiparisID, SiraNo, OdemeTipiID, TaksitSayisi, Tutar)
            VALUES (@SiparisID, 1, @OdemeTipiID, @TaksitSayisi, @Fiyat * @Adet + @KargoUcreti);

        COMMIT TRANSACTION;

        SELECT @SiparisID AS YeniSiparisID,
               N'Sipariş oluşturuldu.' AS Sonuc;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;      -- hatayı çağırana (SSMS / panel) aynen ilet
    END CATCH;
END;
GO

/* sp_SiparisDurumGuncelle
   Kurallar:
     - Teslim edilmiş / iptal / stokta yok siparişin durumu değişmez.
     - Sipariş geri bir aşamaya alınamaz (ör. Kargoda -> Onaylandı olmaz).
   Duruma göre ilgili tarih sütunu da doldurulur.
   Geçmiş kaydı ve iptal hâlinde stok iadesi TRIGGER tarafından yapılır.*/
CREATE OR ALTER PROCEDURE dbo.sp_SiparisDurumGuncelle
    @SiparisID   INT,
    @YeniDurumID TINYINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @MevcutDurumID TINYINT, @MevcutSira TINYINT, @YeniSira TINYINT;

    BEGIN TRY
        SELECT @MevcutDurumID = s.DurumID, @MevcutSira = d.SiraNo
        FROM dbo.Siparisler AS s
        JOIN dbo.SiparisDurumlari AS d ON d.DurumID = s.DurumID
        WHERE s.SiparisID = @SiparisID;

        SELECT @YeniSira = SiraNo FROM dbo.SiparisDurumlari WHERE DurumID = @YeniDurumID;

        IF @MevcutDurumID IS NULL
            THROW 50030, N'Sipariş bulunamadı.', 1;
        IF @YeniSira IS NULL
            THROW 50031, N'Geçersiz durum.', 1;
        IF @MevcutDurumID IN (6, 7, 8)
            THROW 50032, N'Bu sipariş tamamlanmış ya da iptal edilmiş; durumu değiştirilemez.', 1;
        IF @YeniDurumID = @MevcutDurumID
            THROW 50033, N'Sipariş zaten bu durumda.', 1;
        IF @YeniSira < @MevcutSira AND @YeniDurumID NOT IN (7, 8)
            THROW 50034, N'Sipariş geri bir aşamaya alınamaz.', 1;

        BEGIN TRANSACTION;
            UPDATE dbo.Siparisler
            SET DurumID      = @YeniDurumID,
                OnayTarihi   = CASE WHEN @YeniDurumID = 2 THEN SYSDATETIME() ELSE OnayTarihi   END,
                KargoTarihi  = CASE WHEN @YeniDurumID = 5 THEN SYSDATETIME() ELSE KargoTarihi  END,
                TeslimTarihi = CASE WHEN @YeniDurumID = 6 THEN SYSDATETIME() ELSE TeslimTarihi END
            WHERE SiparisID = @SiparisID;
        COMMIT TRANSACTION;

        SELECT s.SiparisID, d.DurumAdi AS YeniDurum
        FROM dbo.Siparisler AS s
        JOIN dbo.SiparisDurumlari AS d ON d.DurumID = s.DurumID
        WHERE s.SiparisID = @SiparisID;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

/* sp_SiparisIptal
   Bir prosedür başka bir prosedürü çağırabilir: 8 = İptal Edildi.*/
CREATE OR ALTER PROCEDURE dbo.sp_SiparisIptal
    @SiparisID INT
AS
BEGIN
    SET NOCOUNT ON;
    EXEC dbo.sp_SiparisDurumGuncelle @SiparisID = @SiparisID, @YeniDurumID = 8;
END;
GO

/* sp_StokEkle
   WITH (UPDLOCK): okuduğumuz satırı işlem bitene kadar kilitler.
   Aynı anda iki kişi stok eklerse birbirinin üstüne yazmasın diye. */
CREATE OR ALTER PROCEDURE dbo.sp_StokEkle
    @SaticiUrunID INT,
    @Miktar       INT,
    @Aciklama     NVARCHAR(200) = N'Satıcı stok ekledi'
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Onceki INT;

    BEGIN TRY
        IF @Miktar <= 0
            THROW 50040, N'Eklenecek miktar 0''dan büyük olmalı.', 1;

        BEGIN TRANSACTION;
            SELECT @Onceki = StokMiktari
            FROM dbo.SaticiUrunleri WITH (UPDLOCK)
            WHERE SaticiUrunID = @SaticiUrunID;

            IF @Onceki IS NULL
                THROW 50041, N'İlan bulunamadı.', 1;

            UPDATE dbo.SaticiUrunleri
            SET StokMiktari = @Onceki + @Miktar, SonGuncelleme = SYSDATETIME()
            WHERE SaticiUrunID = @SaticiUrunID;

            INSERT INTO dbo.StokHareketleri (SaticiUrunID, HareketTipiID, Miktar,
                                             OncekiStok, SonrakiStok, Aciklama)
            VALUES (@SaticiUrunID, 1, @Miktar, @Onceki, @Onceki + @Miktar, @Aciklama);   -- 1 = GIRIS
        COMMIT TRANSACTION;

        SELECT @SaticiUrunID AS SaticiUrunID, @Onceki AS OncekiStok, @Onceki + @Miktar AS YeniStok;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

/* sp_StokSayimDuzelt
   Depoda sayım yapıldı, sistemdeki stokla fark var (kayıp, kırılan ürün,
   fazla çıkan ürün...). Farkı hesaplayıp uygun hareketi yazar:
     sayılan > sistem -> 4 = DUZELTME_ART
     sayılan < sistem -> 5 = DUZELTME_AZL */
CREATE OR ALTER PROCEDURE dbo.sp_StokSayimDuzelt
    @SaticiUrunID INT,
    @SayilanStok  INT,
    @Aciklama     NVARCHAR(200) = N'Depo sayımı düzeltmesi'
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Onceki INT, @Fark INT;

    BEGIN TRY
        IF @SayilanStok < 0
            THROW 50050, N'Sayılan stok negatif olamaz.', 1;

        BEGIN TRANSACTION;
            SELECT @Onceki = StokMiktari
            FROM dbo.SaticiUrunleri WITH (UPDLOCK)
            WHERE SaticiUrunID = @SaticiUrunID;

            IF @Onceki IS NULL
                THROW 50051, N'İlan bulunamadı.', 1;

            SET @Fark = @SayilanStok - @Onceki;

            IF @Fark <> 0
            BEGIN
                UPDATE dbo.SaticiUrunleri
                SET StokMiktari = @SayilanStok, SonGuncelleme = SYSDATETIME()
                WHERE SaticiUrunID = @SaticiUrunID;

                INSERT INTO dbo.StokHareketleri (SaticiUrunID, HareketTipiID, Miktar,
                                                 OncekiStok, SonrakiStok, Aciklama)
                VALUES (@SaticiUrunID,
                        CASE WHEN @Fark > 0 THEN 4 ELSE 5 END,
                        ABS(@Fark), @Onceki, @SayilanStok, @Aciklama);
            END;
        COMMIT TRANSACTION;

        SELECT @SaticiUrunID AS SaticiUrunID, @Onceki AS SistemdekiStok,
               @SayilanStok AS SayilanStok, @Fark AS Fark;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

/* sp_FiyatGuncelle
   Sadece UPDATE yapıyoruz. eski/yeni fiyatı DegisiklikLog'a yazan şey
   trigger (trg_SaticiUrunleri_DegisiklikLog). */
CREATE OR ALTER PROCEDURE dbo.sp_FiyatGuncelle
    @SaticiUrunID INT,
    @YeniFiyat    DECIMAL(10,2)
AS
BEGIN
    SET NOCOUNT ON;

    IF @YeniFiyat <= 0
        THROW 50060, N'Fiyat 0''dan büyük olmalı.', 1;

    IF NOT EXISTS (SELECT 1 FROM dbo.SaticiUrunleri WHERE SaticiUrunID = @SaticiUrunID)
        THROW 50061, N'İlan bulunamadı.', 1;

    UPDATE dbo.SaticiUrunleri
    SET BirimFiyat = @YeniFiyat, SonGuncelleme = SYSDATETIME()
    WHERE SaticiUrunID = @SaticiUrunID;

    SELECT SaticiUrunID, BirimFiyat AS YeniFiyat
    FROM dbo.SaticiUrunleri
    WHERE SaticiUrunID = @SaticiUrunID;
END;
GO

PRINT N'6 prosedür oluşturuldu.';
