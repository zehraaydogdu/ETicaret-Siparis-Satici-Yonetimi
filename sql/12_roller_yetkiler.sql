/* GRANT  = yetki ver      DENY = açıkça yasakla      REVOKE = verilen yetkiyi geri al

   Rollere TABLOLARA doğrudan yetki VERMİYORUZ. Sadece VIEW'lara (okuma)
   ve PROSEDÜRLERE (işlem) yetki veriyoruz. Prosedür tablolara kendisi
   erişir ("ownership chaining"). Böylece herkes kurallarımızdan
   (stok kontrolü, transaction, log) geçmek ZORUNDA kalır; kimse
   tabloya doğrudan INSERT/DELETE yapıp kuralları atlayamaz.

   4 ROL:
     rol_Yonetici         : her şey (veritabanı sahibi yetkisi)
     rol_MusteriHizmetleri: sipariş oluştur / ilerlet / iptal, sipariş raporları
     rol_Satici           : stok ekle, sayım düzelt, fiyat güncelle, kendi raporları
     rol_Analist          : SADECE rapor (view) okuma

   Deneme kullanıcıları "WITHOUT LOGIN" oluşturulur: şifresi yoktur,
   sunucuya giriş yapamaz. sadece "EXECUTE AS" ile yetki denemek içindir.*/

USE ETicaretDB;
GO

DROP USER IF EXISTS kullanici_yonetici;
DROP USER IF EXISTS kullanici_musterihizmetleri;
DROP USER IF EXISTS kullanici_satici;
DROP USER IF EXISTS kullanici_analist;
DROP ROLE IF EXISTS rol_Yonetici;
DROP ROLE IF EXISTS rol_MusteriHizmetleri;
DROP ROLE IF EXISTS rol_Satici;
DROP ROLE IF EXISTS rol_Analist;
GO

ALTER TABLE dbo.StokHareketleri DROP CONSTRAINT IF EXISTS DF_StokHareketleri_Kullanici;
ALTER TABLE dbo.StokHareketleri ADD CONSTRAINT DF_StokHareketleri_Kullanici
    DEFAULT (CASE WHEN USER_NAME() = N'dbo' THEN SUSER_SNAME() ELSE USER_NAME() END) FOR Kullanici;

ALTER TABLE dbo.DegisiklikLog DROP CONSTRAINT IF EXISTS DF_DegisiklikLog_Kullanici;
ALTER TABLE dbo.DegisiklikLog ADD CONSTRAINT DF_DegisiklikLog_Kullanici
    DEFAULT (CASE WHEN USER_NAME() = N'dbo' THEN SUSER_SNAME() ELSE USER_NAME() END) FOR Kullanici;
GO

CREATE ROLE rol_Yonetici;
CREATE ROLE rol_MusteriHizmetleri;
CREATE ROLE rol_Satici;
CREATE ROLE rol_Analist;
GO

-- Yönetici: hazır "db_owner" rolüne üye yapıyoruz (her şeye yetkili)
ALTER ROLE db_owner ADD MEMBER rol_Yonetici;

-- Analist: sadece rapor view'larını ve okuma fonksiyonlarını kullanabilir
GRANT SELECT ON dbo.vw_SiparisOzeti        TO rol_Analist;
GRANT SELECT ON dbo.vw_SaticiPerformansi   TO rol_Analist;
GRANT SELECT ON dbo.vw_KritikStok          TO rol_Analist;
GRANT SELECT ON dbo.vw_AylikSatis          TO rol_Analist;
GRANT SELECT ON dbo.vw_KategoriSatis       TO rol_Analist;
GRANT SELECT ON dbo.vw_StokHareketDetayi   TO rol_Analist;
GRANT SELECT ON dbo.vw_EyaletSatis         TO rol_Analist;
GRANT SELECT ON dbo.vw_IlanArama           TO rol_Analist;
GRANT SELECT ON dbo.fn_SaticininUrunleri   TO rol_Analist;
GRANT SELECT ON dbo.fn_StokGecmisi         TO rol_Analist;
GRANT SELECT ON dbo.fn_SiparisDetayi       TO rol_Analist;
GRANT EXECUTE ON dbo.fn_SiparisToplami     TO rol_Analist;
GRANT EXECUTE ON dbo.fn_SaticiCirosu       TO rol_Analist;
GRANT EXECUTE ON dbo.fn_StokDurumu         TO rol_Analist;

-- Müşteri hizmetleri: sipariş işlemleri + sipariş raporları
GRANT EXECUTE ON dbo.sp_SiparisOlustur       TO rol_MusteriHizmetleri;
GRANT EXECUTE ON dbo.sp_SiparisDurumGuncelle TO rol_MusteriHizmetleri;
GRANT EXECUTE ON dbo.sp_SiparisIptal         TO rol_MusteriHizmetleri;
GRANT SELECT  ON dbo.vw_SiparisOzeti         TO rol_MusteriHizmetleri;
GRANT SELECT  ON dbo.vw_IlanArama            TO rol_MusteriHizmetleri;
GRANT SELECT  ON dbo.fn_SiparisDetayi        TO rol_MusteriHizmetleri;

-- Satıcı: stok ve fiyat işlemleri + stok raporları
GRANT EXECUTE ON dbo.sp_StokEkle             TO rol_Satici;
GRANT EXECUTE ON dbo.sp_StokSayimDuzelt      TO rol_Satici;
GRANT EXECUTE ON dbo.sp_FiyatGuncelle        TO rol_Satici;
GRANT SELECT  ON dbo.vw_KritikStok           TO rol_Satici;
GRANT SELECT  ON dbo.vw_IlanArama            TO rol_Satici;
GRANT SELECT  ON dbo.fn_SaticininUrunleri    TO rol_Satici;
GRANT SELECT  ON dbo.fn_StokGecmisi          TO rol_Satici;

-- Ham (işlenmemiş) veriye kimse erişemesin: açıkça yasakla
DENY SELECT ON SCHEMA::ham TO rol_Analist, rol_MusteriHizmetleri, rol_Satici;
GO


CREATE USER kullanici_yonetici          WITHOUT LOGIN;
CREATE USER kullanici_musterihizmetleri WITHOUT LOGIN;
CREATE USER kullanici_satici            WITHOUT LOGIN;
CREATE USER kullanici_analist           WITHOUT LOGIN;

ALTER ROLE rol_Yonetici          ADD MEMBER kullanici_yonetici;
ALTER ROLE rol_MusteriHizmetleri ADD MEMBER kullanici_musterihizmetleri;
ALTER ROLE rol_Satici            ADD MEMBER kullanici_satici;
ALTER ROLE rol_Analist           ADD MEMBER kullanici_analist;
GO

/* Kim hangi yetkiye sahip? (özet tablo) */
SELECT pr.name                 AS Rol,
       pe.state_desc           AS Izin,           -- GRANT / DENY
       pe.permission_name      AS Yetki,          -- SELECT / EXECUTE
       CASE WHEN pe.class_desc = 'SCHEMA' THEN 'SCHEMA::' + SCHEMA_NAME(pe.major_id)
            ELSE OBJECT_NAME(pe.major_id) END AS Nesne
FROM sys.database_permissions AS pe
JOIN sys.database_principals  AS pr ON pr.principal_id = pe.grantee_principal_id
WHERE pr.name LIKE 'rol[_]%'
ORDER BY Rol, Yetki, Nesne;
GO

PRINT N'4 rol ve 4 deneme kullanıcısı oluşturuldu.';
GO

/* YETKİ TESTLERİ */

/* ---------- Test 1: Analist rapor okuyabilir (BAŞARILI olmalı) ---------- */
EXECUTE AS USER = 'kullanici_analist';
    SELECT USER_NAME() AS SuAnkiKullanici;
    SELECT TOP 3 Donem, SiparisSayisi, Ciro FROM dbo.vw_AylikSatis ORDER BY Ciro DESC;
REVERT;
GO

/* ---------- Test 2: Analist tabloyu doğrudan okuyamaz (BEKLENEN HATA) ---------- */
EXECUTE AS USER = 'kullanici_analist';
    SELECT TOP 3 * FROM dbo.Siparisler;
REVERT;
GO
REVERT;   -- hata sonrası kimlik geri dönmemiş olabilir; garantiye alıyoruz
GO

/* ---------- Test 3: Analist sipariş oluşturamaz (BEKLENEN HATA) ---------- */
EXECUTE AS USER = 'kullanici_analist';
    EXEC dbo.sp_SiparisOlustur @MusteriID = 1, @SaticiUrunID = 27, @Adet = 1;
REVERT;
GO
REVERT;
GO

/* ---------- Test 4: Satıcı prosedürle stok ekleyebilir (BAŞARILI olmalı) ----------
   Satıcının SaticiUrunleri tablosuna yetkisi YOK, ama prosedüre var.
   Prosedür tabloya kendisi erişir (ownership chaining).                 */
EXECUTE AS USER = 'kullanici_satici';
    EXEC dbo.sp_StokEkle @SaticiUrunID = 27, @Miktar = 5, @Aciklama = N'Satıcı panelinden stok girişi';
REVERT;
GO

/* ---------- Test 5: Satıcı tabloyu elle değiştiremez (BEKLENEN HATA) ---------- */
EXECUTE AS USER = 'kullanici_satici';
    UPDATE dbo.SaticiUrunleri SET StokMiktari = 1000 WHERE SaticiUrunID = 27;
REVERT;
GO
REVERT;
GO

/* ---------- Test 6: Stok hareketinde "Kullanici" sütunu kimi gösteriyor? ----------
   Test 4'teki hareketin Kullanici sütununda "kullanici_satici" yazmalı:
   kimin ne yaptığı otomatik kayıt altında.                               */
SELECT TOP 2 HareketID, HareketTipi, Miktar, OncekiStok, SonrakiStok, Kullanici, Aciklama
FROM dbo.vw_StokHareketDetayi
WHERE SaticiUrunID = 27
ORDER BY HareketID DESC;
GO
