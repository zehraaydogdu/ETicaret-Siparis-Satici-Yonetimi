/*   vw_SiparisOzeti        - her siparişin müşterisi, durumu, tutarı
     vw_SaticiPerformansi   - satıcı karnesi: ciro, puan, geç teslim oranı
     vw_KritikStok          - stoğu bitmiş veya bitmek üzere olan ilanlar
     vw_AylikSatis          - ay ay sipariş sayısı ve ciro
     vw_KategoriSatis       - kategori bazında satış
     vw_StokHareketDetayi   - tüm stok hareketleri, okunaklı hâlde
     vw_EyaletSatis         - eyalet/bölge bazında satış + harita koordinatı
     vw_IlanArama           - paneldeki ürün arama kutusunun okuduğu ilan listesi */

USE ETicaretDB;
GO

/* vw_SiparisOzeti */
CREATE OR ALTER VIEW dbo.vw_SiparisOzeti
AS
SELECT s.SiparisID,
       s.SiparisKodu,
       s.MusteriID,
       sh.SehirAdi                                   AS MusteriSehri,
       e.EyaletKodu                                  AS MusteriEyaleti,
       d.DurumAdi                                    AS Durum,
       s.SiparisTarihi,
       s.TahminiTeslimTarihi,
       s.TeslimTarihi,
       s.GecikmeGun,
       ISNULL(k.KalemSayisi, 0)                      AS KalemSayisi,
       ISNULL(k.UrunAdedi, 0)                        AS UrunAdedi,
       ISNULL(k.UrunTutari, 0)                       AS UrunTutari,
       ISNULL(k.KargoTutari, 0)                      AS KargoTutari,
       ISNULL(k.UrunTutari, 0) + ISNULL(k.KargoTutari, 0) AS ToplamTutar,
       ISNULL(o.OdenenTutar, 0)                      AS OdenenTutar
FROM dbo.Siparisler       AS s
JOIN dbo.Musteriler       AS m  ON m.MusteriID  = s.MusteriID
JOIN dbo.Sehirler         AS sh ON sh.SehirID   = m.SehirID
JOIN dbo.Eyaletler        AS e  ON e.EyaletID   = sh.EyaletID
JOIN dbo.SiparisDurumlari AS d  ON d.DurumID    = s.DurumID
LEFT JOIN (SELECT SiparisID,
                  COUNT(*)         AS KalemSayisi,
                  SUM(Adet)        AS UrunAdedi,
                  SUM(AraToplam)   AS UrunTutari,
                  SUM(KargoUcreti) AS KargoTutari
           FROM dbo.SiparisKalemleri
           GROUP BY SiparisID) AS k ON k.SiparisID = s.SiparisID
LEFT JOIN (SELECT SiparisID, SUM(Tutar) AS OdenenTutar
           FROM dbo.Odemeler
           GROUP BY SiparisID) AS o ON o.SiparisID = s.SiparisID;
GO

/* vw_SaticiPerformansi
   - satis : sipariş sayısı, satılan adet, ciro, geç teslim oranı
   - puan  : satıcının yer aldığı siparişlerin ortalama yorum puanı
   - ilan  : ilan sayısı, toplam stok, kritik stoktaki ilan sayısı
   KomisyonTutari = platformun bu satıcıdan kazandığı para */
CREATE OR ALTER VIEW dbo.vw_SaticiPerformansi
AS
WITH satis AS (
    SELECT su.SaticiID,
           COUNT(DISTINCT k.SiparisID) AS SiparisSayisi,
           SUM(k.Adet)                 AS SatilanAdet,
           SUM(k.AraToplam)            AS Ciro,
           CAST(100.0 * COUNT(DISTINCT CASE WHEN s.GecikmeGun > 0 THEN k.SiparisID END)
                / NULLIF(COUNT(DISTINCT CASE WHEN s.TeslimTarihi IS NOT NULL THEN k.SiparisID END), 0)
                AS DECIMAL(5,2))       AS GecTeslimYuzdesi
    FROM dbo.SiparisKalemleri AS k
    JOIN dbo.SaticiUrunleri   AS su ON su.SaticiUrunID = k.SaticiUrunID
    JOIN dbo.Siparisler       AS s  ON s.SiparisID     = k.SiparisID
    WHERE s.DurumID NOT IN (7, 8)
    GROUP BY su.SaticiID
),
puan AS (
    SELECT x.SaticiID, CAST(AVG(CAST(y.Puan AS DECIMAL(4,2))) AS DECIMAL(3,2)) AS OrtalamaPuan
    FROM (SELECT DISTINCT su.SaticiID, k.SiparisID
          FROM dbo.SiparisKalemleri AS k
          JOIN dbo.SaticiUrunleri   AS su ON su.SaticiUrunID = k.SaticiUrunID) AS x
    JOIN dbo.Yorumlar AS y ON y.SiparisID = x.SiparisID
    GROUP BY x.SaticiID
),
ilan AS (
    SELECT SaticiID,
           COUNT(*)                                               AS IlanSayisi,
           SUM(StokMiktari)                                       AS ToplamStok,
           SUM(CASE WHEN StokMiktari <= KritikStok THEN 1 ELSE 0 END) AS KritikIlanSayisi
    FROM dbo.SaticiUrunleri
    GROUP BY SaticiID
)
SELECT st.SaticiID,
       st.MagazaAdi,
       sh.SehirAdi                                         AS Sehir,
       e.EyaletKodu                                        AS Eyalet,
       st.KayitTarihi,
       ISNULL(sa.SiparisSayisi, 0)                         AS SiparisSayisi,
       ISNULL(sa.SatilanAdet, 0)                           AS SatilanAdet,
       ISNULL(sa.Ciro, 0)                                  AS Ciro,
       CAST(ISNULL(sa.Ciro, 0) * st.KomisyonOrani / 100 AS DECIMAL(12,2)) AS KomisyonTutari,
       p.OrtalamaPuan,
       sa.GecTeslimYuzdesi,
       ISNULL(i.IlanSayisi, 0)                             AS IlanSayisi,
       ISNULL(i.ToplamStok, 0)                             AS ToplamStok,
       ISNULL(i.KritikIlanSayisi, 0)                       AS KritikIlanSayisi
FROM dbo.Saticilar  AS st
JOIN dbo.Sehirler   AS sh ON sh.SehirID  = st.SehirID
JOIN dbo.Eyaletler  AS e  ON e.EyaletID  = sh.EyaletID
LEFT JOIN satis     AS sa ON sa.SaticiID = st.SaticiID
LEFT JOIN puan      AS p  ON p.SaticiID  = st.SaticiID
LEFT JOIN ilan      AS i  ON i.SaticiID  = st.SaticiID;
GO

/* vw_KritikStok */
CREATE OR ALTER VIEW dbo.vw_KritikStok
AS
SELECT su.SaticiUrunID,
       st.SaticiID,
       st.MagazaAdi,
       u.UrunAdi,
       k.KategoriAdiTR                                  AS Kategori,
       su.BirimFiyat,
       su.StokMiktari,
       su.KritikStok,
       dbo.fn_StokDurumu(su.StokMiktari, su.KritikStok) AS StokDurumu
FROM dbo.SaticiUrunleri AS su
JOIN dbo.Saticilar      AS st ON st.SaticiID   = su.SaticiID
JOIN dbo.Urunler        AS u  ON u.UrunID      = su.UrunID
JOIN dbo.Kategoriler    AS k  ON k.KategoriID  = u.KategoriID
WHERE su.SatistaMi = 1
  AND su.StokMiktari <= su.KritikStok;
GO

/* w_AylikSatis */
CREATE OR ALTER VIEW dbo.vw_AylikSatis
AS
SELECT YEAR(s.SiparisTarihi)                              AS Yil,
       MONTH(s.SiparisTarihi)                             AS Ay,
       FORMAT(MIN(s.SiparisTarihi), 'yyyy-MM')            AS Donem,
       COUNT(DISTINCT s.SiparisID)                        AS SiparisSayisi,
       SUM(k.Adet)                                        AS SatilanAdet,
       SUM(k.AraToplam)                                   AS Ciro,
       CAST(SUM(k.AraToplam) / COUNT(DISTINCT s.SiparisID) AS DECIMAL(10,2)) AS OrtalamaSepet
FROM dbo.Siparisler       AS s
JOIN dbo.SiparisKalemleri AS k ON k.SiparisID = s.SiparisID
WHERE s.DurumID NOT IN (7, 8)
GROUP BY YEAR(s.SiparisTarihi), MONTH(s.SiparisTarihi);
GO

/* vw_KategoriSatis */
CREATE OR ALTER VIEW dbo.vw_KategoriSatis
AS
SELECT kt.KategoriID,
       kt.KategoriAdiTR                                   AS Kategori,
       COUNT(DISTINCT k.SiparisID)                        AS SiparisSayisi,
       SUM(k.Adet)                                        AS SatilanAdet,
       SUM(k.AraToplam)                                   AS Ciro,
       CAST(AVG(k.BirimFiyat) AS DECIMAL(10,2))           AS OrtalamaFiyat
FROM dbo.SiparisKalemleri AS k
JOIN dbo.Siparisler       AS s  ON s.SiparisID     = k.SiparisID
JOIN dbo.SaticiUrunleri   AS su ON su.SaticiUrunID = k.SaticiUrunID
JOIN dbo.Urunler          AS u  ON u.UrunID        = su.UrunID
JOIN dbo.Kategoriler      AS kt ON kt.KategoriID   = u.KategoriID
WHERE s.DurumID NOT IN (7, 8)
GROUP BY kt.KategoriID, kt.KategoriAdiTR;
GO

/* vw_StokHareketDetayi */
CREATE OR ALTER VIEW dbo.vw_StokHareketDetayi
AS
SELECT h.HareketID,
       h.HareketTarihi,
       st.MagazaAdi,
       u.UrunAdi,
       h.SaticiUrunID,
       t.TipAdi                                     AS HareketTipi,
       CASE WHEN t.Yon = 1 THEN N'Artış' ELSE N'Azalış' END AS Yon,
       h.Miktar,
       h.OncekiStok,
       h.SonrakiStok,
       h.SiparisID,
       h.Kullanici,
       h.Aciklama
FROM dbo.StokHareketleri AS h
JOIN dbo.HareketTipleri  AS t  ON t.HareketTipiID = h.HareketTipiID
JOIN dbo.SaticiUrunleri  AS su ON su.SaticiUrunID = h.SaticiUrunID
JOIN dbo.Saticilar       AS st ON st.SaticiID     = su.SaticiID
JOIN dbo.Urunler         AS u  ON u.UrunID        = su.UrunID;
GO

/* vw_EyaletSatis */
CREATE OR ALTER VIEW dbo.vw_EyaletSatis
AS
WITH siparis AS (
    SELECT sh.EyaletID,
           COUNT(DISTINCT s.MusteriID) AS MusteriSayisi,
           COUNT(DISTINCT s.SiparisID) AS SiparisSayisi,
           SUM(k.AraToplam)            AS Ciro
    FROM dbo.Siparisler       AS s
    JOIN dbo.Musteriler       AS m  ON m.MusteriID = s.MusteriID
    JOIN dbo.Sehirler         AS sh ON sh.SehirID  = m.SehirID
    JOIN dbo.SiparisKalemleri AS k  ON k.SiparisID = s.SiparisID
    WHERE s.DurumID NOT IN (7, 8)
    GROUP BY sh.EyaletID
),
konum AS (
    SELECT sh.EyaletID, AVG(p.Enlem) AS Enlem, AVG(p.Boylam) AS Boylam
    FROM dbo.Musteriler   AS m
    JOIN dbo.Sehirler     AS sh ON sh.SehirID   = m.SehirID
    JOIN dbo.PostaKodlari AS p  ON p.PostaKodu  = m.PostaKodu
    GROUP BY sh.EyaletID
)
SELECT b.BolgeAdi       AS Bolge,
       e.EyaletKodu,
       e.EyaletAdi      AS Eyalet,
       ISNULL(s.MusteriSayisi, 0) AS MusteriSayisi,
       ISNULL(s.SiparisSayisi, 0) AS SiparisSayisi,
       ISNULL(s.Ciro, 0)          AS Ciro,
       CAST(k.Enlem  AS DECIMAL(9,6)) AS Enlem,
       CAST(k.Boylam AS DECIMAL(9,6)) AS Boylam
FROM dbo.Eyaletler AS e
JOIN dbo.Bolgeler  AS b ON b.BolgeID = e.BolgeID
LEFT JOIN siparis  AS s ON s.EyaletID = e.EyaletID
LEFT JOIN konum    AS k ON k.EyaletID = e.EyaletID;
GO

/* vw_IlanArama
   Paneldeki ürün arama kutusu bu view'dan okur. İlan numarası bilmeye gerek kalmaz.
   AramaMetni = ürün adı + kategori + mağaza adı (CONCAT_WS araya boşluk koyarak birleştirir).
   COLLATE ile bu sütunun karşılaştırma kuralını değiştiriyoruz:
     CI (case insensitive)   -> büyük/küçük harf fark etmez : 'VALİZ' = 'valiz'
     AI (accent insensitive) -> Türkçe harf fark etmez      : 'canta' = 'çanta' */
CREATE OR ALTER VIEW dbo.vw_IlanArama
AS
SELECT su.SaticiUrunID,
       u.UrunAdi,
       k.KategoriID,
       k.KategoriAdiTR                                  AS Kategori,
       st.MagazaAdi,
       su.BirimFiyat,
       su.StokMiktari,
       su.KritikStok,
       dbo.fn_StokDurumu(su.StokMiktari, su.KritikStok) AS StokDurumu,
       su.SatistaMi,
       su.SonGuncelleme,
       CONCAT_WS(N' ', u.UrunAdi, k.KategoriAdiTR, st.MagazaAdi)
           COLLATE Latin1_General_100_CI_AI             AS AramaMetni
FROM dbo.SaticiUrunleri AS su
JOIN dbo.Saticilar      AS st ON st.SaticiID  = su.SaticiID
JOIN dbo.Urunler        AS u  ON u.UrunID     = su.UrunID
JOIN dbo.Kategoriler    AS k  ON k.KategoriID = u.KategoriID;
GO

PRINT N'8 view oluşturuldu.';
