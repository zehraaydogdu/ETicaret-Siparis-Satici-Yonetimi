USE ETicaretDB;
GO

SELECT SaticiUrunID, BirimFiyat, StokMiktari, KritikStok,
       dbo.fn_StokDurumu(StokMiktari, KritikStok) AS StokDurumu
FROM SaticiUrunleri
WHERE SaticiUrunID = 27;
GO

/* 2 adet sipariş ver -> stok 2 azalmalı
   Prosedür 3 tabloya yazar (Siparisler, SiparisKalemleri, Odemeler).
   Stoğu düşen ve hareketi kaydeden şey TRIGGER'dır. */
EXEC sp_SiparisOlustur @MusteriID = 1, @SaticiUrunID = 27, @Adet = 2;

SELECT SaticiUrunID, StokMiktari FROM SaticiUrunleri WHERE SaticiUrunID = 27;

SELECT TOP 1 HareketID, HareketTipi, Yon, Miktar, OncekiStok, SonrakiStok, SiparisID, Aciklama
FROM vw_StokHareketDetayi
WHERE SaticiUrunID = 27
ORDER BY HareketID DESC;
GO

/* ---------- BÖLÜM 2: Stoktan fazla sipariş (BEKLENEN HATA) ----------
   Trigger "Yetersiz stok" hatası verir. Transaction sayesinde ne sipariş,
   ne kalem, ne ödeme kaydedilir: "ya hepsi ya hiçbiri".               */
EXEC sp_SiparisOlustur @MusteriID = 1, @SaticiUrunID = 27, @Adet = 50;
GO

/* ---------- BÖLÜM 3: Hata sonrası kontrol ----------
   Son sipariş hâlâ Bölüm 1'deki sipariş olmalı; stok değişmemiş olmalı. */
SELECT MAX(SiparisID) AS SonSiparisID FROM Siparisler;
SELECT SaticiUrunID, StokMiktari FROM SaticiUrunleri WHERE SaticiUrunID = 27;
GO

/* ---------- BÖLÜM 4: Siparişi ilerlet: Onaylandı -> Kargoya Verildi ---------- */
DECLARE @Siparis INT = (SELECT MAX(SiparisID) FROM Siparisler WHERE MusteriID = 1);
EXEC sp_SiparisDurumGuncelle @SiparisID = @Siparis, @YeniDurumID = 2;   -- Onaylandı
EXEC sp_SiparisDurumGuncelle @SiparisID = @Siparis, @YeniDurumID = 5;   -- Kargoya Verildi
GO

/* ---------- BÖLÜM 5: Siparişi iptal et -> stok 2 artmalı ---------- */
DECLARE @Siparis INT = (SELECT MAX(SiparisID) FROM Siparisler WHERE MusteriID = 1);
EXEC sp_SiparisIptal @SiparisID = @Siparis;

SELECT SaticiUrunID, StokMiktari FROM SaticiUrunleri WHERE SaticiUrunID = 27;

-- Siparişin baştan sona durum geçmişi (trigger yazdı)
SELECT g.DegisimTarihi, e.DurumAdi AS EskiDurum, y.DurumAdi AS YeniDurum, g.Aciklama
FROM SiparisDurumGecmisi g
LEFT JOIN SiparisDurumlari e ON e.DurumID = g.EskiDurumID
JOIN SiparisDurumlari y      ON y.DurumID = g.YeniDurumID
WHERE g.SiparisID = @Siparis
ORDER BY g.GecmisID;
GO

/* ---------- BÖLÜM 6: Satıcı stok ekliyor (+20) ---------- */
EXEC sp_StokEkle @SaticiUrunID = 27, @Miktar = 20, @Aciklama = N'Yeni sevkiyat geldi';
GO

/* ---------- BÖLÜM 7: Depo sayımı: 1 ürün kırık çıktı (fire) ---------- */
DECLARE @Sayilan INT = (SELECT StokMiktari - 1 FROM SaticiUrunleri WHERE SaticiUrunID = 27);
EXEC sp_StokSayimDuzelt @SaticiUrunID = 27, @SayilanStok = @Sayilan, @Aciklama = N'1 ürün kırık çıktı';
GO

/* ---------- BÖLÜM 8: Fiyat değişikliği -> DegisiklikLog'a yazılmalı ---------- */
EXEC sp_FiyatGuncelle @SaticiUrunID = 27, @YeniFiyat = 99.90;

SELECT TOP 3 LogID, TabloAdi, KayitID, SutunAdi, EskiDeger, YeniDeger, Kullanici, IslemTarihi
FROM DegisiklikLog
ORDER BY LogID DESC;
GO

/* ---------- BÖLÜM 9: Sipariş silme denemesi (BEKLENEN HATA) ---------- */
DELETE FROM Siparisler WHERE SiparisID = 1;
GO

/* ---------- BÖLÜM 10: Stok hareketini değiştirme denemesi (BEKLENEN HATA) ---------- */
UPDATE StokHareketleri SET Miktar = 999 WHERE SaticiUrunID = 27;
GO

/* ---------- BÖLÜM 11: İlanın TÜM stok geçmişi ----------
   Olist'ten gelen geçmiş + bugün yaptığımız her artış ve azalış.     */
SELECT * FROM dbo.fn_StokGecmisi(27) ORDER BY HareketTarihi, HareketID;
GO
