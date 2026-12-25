/* ham şemasındaki Olist verisini temizleyip asıl tablolarımıza aktarma

   - TRY_CONVERT : metni sayıya/tarihe çevir. Çevrilemiyorsa hata verme NULL döndür.
   - NULLIF(x,''): boş metni NULL yap.
   - LOWER/TRIM  : büyük-küçük harf ve baştaki/sondaki boşluk farkını yok et.
   - ROW_NUMBER  : tekrar eden kayıtlardan birini seçmek için sıra numarası ver. */

USE ETicaretDB;
GO
SET NOCOUNT ON;
GO

/* KATEGORİLER */
INSERT INTO dbo.Kategoriler (KategoriAdiPT, KategoriAdiEN, KategoriAdiTR)
SELECT tr.PT,
       COALESCE(c.product_category_name_english, tr.EN), -- İlk dolu olanı alır
       tr.TR
FROM (VALUES
    ('agro_industria_e_comercio', NULL, N'Tarım Endüstrisi ve Ticaret'),
    ('alimentos', NULL, N'Gıda'),
    ('alimentos_bebidas', NULL, N'Gıda ve İçecek'),
    ('artes', NULL, N'Sanat'),
    ('artes_e_artesanato', NULL, N'Sanat ve El Sanatları'),
    ('artigos_de_festas', NULL, N'Parti Malzemeleri'),
    ('artigos_de_natal', NULL, N'Yılbaşı Ürünleri'),
    ('audio', NULL, N'Ses Sistemleri'),
    ('automotivo', NULL, N'Otomotiv'),
    ('bebes', NULL, N'Bebek'),
    ('bebidas', NULL, N'İçecek'),
    ('beleza_saude', NULL, N'Sağlık ve Güzellik'),
    ('brinquedos', NULL, N'Oyuncak'),
    ('cama_mesa_banho', NULL, N'Ev Tekstili'),
    ('casa_conforto', NULL, N'Ev Konforu'),
    ('casa_conforto_2', NULL, N'Ev Konforu 2'),
    ('casa_construcao', NULL, N'Yapı Market'),
    ('cds_dvds_musicais', NULL, N'Müzik CD ve DVD'),
    ('cine_foto', NULL, N'Fotoğraf ve Kamera'),
    ('climatizacao', NULL, N'İklimlendirme'),
    ('consoles_games', NULL, N'Konsol ve Oyun'),
    ('construcao_ferramentas_construcao', NULL, N'İnşaat Aletleri'),
    ('construcao_ferramentas_ferramentas', NULL, N'El Aletleri'),
    ('construcao_ferramentas_iluminacao', NULL, N'Aydınlatma'),
    ('construcao_ferramentas_jardim', NULL, N'Bahçe Yapı Aletleri'),
    ('construcao_ferramentas_seguranca', NULL, N'İş Güvenliği'),
    ('cool_stuff', NULL, N'İlginç Ürünler'),
    ('dvds_blu_ray', NULL, N'DVD ve Blu-ray'),
    ('eletrodomesticos', NULL, N'Ev Aletleri'),
    ('eletrodomesticos_2', NULL, N'Ev Aletleri 2'),
    ('eletronicos', NULL, N'Elektronik'),
    ('eletroportateis', NULL, N'Küçük Ev Aletleri'),
    ('esporte_lazer', NULL, N'Spor ve Outdoor'),
    ('fashion_bolsas_e_acessorios', NULL, N'Çanta ve Aksesuar'),
    ('fashion_calcados', NULL, N'Ayakkabı'),
    ('fashion_esporte', NULL, N'Spor Giyim'),
    ('fashion_roupa_feminina', NULL, N'Kadın Giyim'),
    ('fashion_roupa_infanto_juvenil', NULL, N'Çocuk Giyim'),
    ('fashion_roupa_masculina', NULL, N'Erkek Giyim'),
    ('fashion_underwear_e_moda_praia', NULL, N'İç Giyim ve Plaj'),
    ('ferramentas_jardim', NULL, N'Bahçe Aletleri'),
    ('flores', NULL, N'Çiçek'),
    ('fraldas_higiene', NULL, N'Bebek Bezi ve Hijyen'),
    ('industria_comercio_e_negocios', NULL, N'Sanayi ve İş Dünyası'),
    ('informatica_acessorios', NULL, N'Bilgisayar Aksesuarları'),
    ('instrumentos_musicais', NULL, N'Müzik Aletleri'),
    ('la_cuisine', NULL, N'Mutfak Gereçleri'),
    ('livros_importados', NULL, N'İthal Kitaplar'),
    ('livros_interesse_geral', NULL, N'Genel Kitaplar'),
    ('livros_tecnicos', NULL, N'Teknik Kitaplar'),
    ('malas_acessorios', NULL, N'Valiz ve Aksesuar'),
    ('market_place', NULL, N'Pazar Yeri'),
    ('moveis_colchao_e_estofado', NULL, N'Yatak ve Döşemeli Mobilya'),
    ('moveis_cozinha_area_de_servico_jantar_e_jardim', NULL, N'Mutfak ve Bahçe Mobilyası'),
    ('moveis_decoracao', NULL, N'Mobilya ve Dekorasyon'),
    ('moveis_escritorio', NULL, N'Ofis Mobilyası'),
    ('moveis_quarto', NULL, N'Yatak Odası Mobilyası'),
    ('moveis_sala', NULL, N'Oturma Odası Mobilyası'),
    ('musica', NULL, N'Müzik'),
    ('papelaria', NULL, N'Kırtasiye'),
    ('pc_gamer', 'pc_gamer', N'Oyuncu Bilgisayarı'),
    ('pcs', NULL, N'Bilgisayar'),
    ('perfumaria', NULL, N'Parfüm'),
    ('pet_shop', NULL, N'Evcil Hayvan'),
    ('portateis_casa_forno_e_cafe', NULL, N'Fırın ve Kahve Makineleri'),
    ('portateis_cozinha_e_preparadores_de_alimentos', 'kitchen_food_processors', N'Mutfak Robotları'),
    ('relogios_presentes', NULL, N'Saat ve Hediyelik'),
    ('seguros_e_servicos', NULL, N'Sigorta ve Hizmetler'),
    ('sinalizacao_e_seguranca', NULL, N'Sinyalizasyon ve Güvenlik'),
    ('tablets_impressao_imagem', NULL, N'Tablet ve Yazıcı'),
    ('telefonia', NULL, N'Cep Telefonu'),
    ('telefonia_fixa', NULL, N'Sabit Telefon'),
    ('utilidades_domesticas', NULL, N'Ev Gereçleri'),
    ('sem_categoria', 'no_category', N'Kategorisiz')
) AS tr (PT, EN, TR)
LEFT JOIN ham.kategori_ceviri AS c ON c.product_category_name = tr.PT;
PRINT N'Kategoriler aktarıldı.';
GO

/* POSTA KODLARI
   Aynı posta kodu yüzlerce kez tekrar ediyor. 
   Her posta kodu için ort koordinatı alıp tek satır yapıyoruz. */
WITH tum_kodlar AS (
    SELECT customer_zip_code_prefix AS PostaKodu FROM ham.musteriler
    UNION
    SELECT seller_zip_code_prefix FROM ham.saticilar
    UNION
    SELECT geolocation_zip_code_prefix FROM ham.konumlar
),
koordinat AS (
    SELECT geolocation_zip_code_prefix AS PostaKodu,
           AVG(TRY_CONVERT(FLOAT, geolocation_lat)) AS Enlem,
           AVG(TRY_CONVERT(FLOAT, geolocation_lng)) AS Boylam
    FROM ham.konumlar
    WHERE TRY_CONVERT(FLOAT, geolocation_lat) BETWEEN -34 AND 6      
      AND TRY_CONVERT(FLOAT, geolocation_lng) BETWEEN -74 AND -34   
    GROUP BY geolocation_zip_code_prefix
)
INSERT INTO dbo.PostaKodlari (PostaKodu, Enlem, Boylam)
SELECT t.PostaKodu, CAST(k.Enlem AS DECIMAL(9,6)), CAST(k.Boylam AS DECIMAL(9,6))
FROM tum_kodlar AS t
LEFT JOIN koordinat AS k ON k.PostaKodu = t.PostaKodu
WHERE LEN(t.PostaKodu) = 5;
PRINT N'Posta kodları aktarıldı.';
GO

/* ŞEHİRLER */
WITH sehirler AS (
    SELECT customer_state AS EyaletKodu, LOWER(TRIM(customer_city)) AS SehirAdi FROM ham.musteriler
    UNION
    SELECT seller_state, LOWER(TRIM(seller_city)) FROM ham.saticilar
)
INSERT INTO dbo.Sehirler (EyaletID, SehirAdi)
SELECT e.EyaletID, s.SehirAdi
FROM sehirler AS s
JOIN dbo.Eyaletler AS e ON e.EyaletKodu = s.EyaletKodu;
PRINT N'Şehirler aktarıldı.';
GO

/* MÜŞTERİLER */
WITH siralı AS (
    SELECT m.customer_unique_id,
           m.customer_zip_code_prefix,
           m.customer_state,
           LOWER(TRIM(m.customer_city)) AS sehir,
           TRY_CONVERT(DATETIME2(0), s.order_purchase_timestamp) AS siparis_tarihi,
           ROW_NUMBER() OVER (PARTITION BY m.customer_unique_id
                              ORDER BY TRY_CONVERT(DATETIME2(0), s.order_purchase_timestamp)) AS sira
    FROM ham.musteriler AS m
    JOIN ham.siparisler AS s ON s.customer_id = m.customer_id
)
INSERT INTO dbo.Musteriler (MusteriKodu, SehirID, PostaKodu, KayitTarihi)
SELECT r.customer_unique_id, sh.SehirID, r.customer_zip_code_prefix, r.siparis_tarihi
FROM siralı AS r
JOIN dbo.Eyaletler AS e  ON e.EyaletKodu = r.customer_state
JOIN dbo.Sehirler  AS sh ON sh.EyaletID = e.EyaletID AND sh.SehirAdi = r.sehir
WHERE r.sira = 1
ORDER BY r.siparis_tarihi;          -- MusteriID'ler kayıt sırasına göre artsın
PRINT N'Müşteriler aktarıldı.';
GO

/* SATICILAR
   Olist satıcı adı vermiyor. */
WITH ilk_satis AS (
    SELECT k.seller_id, MIN(TRY_CONVERT(DATETIME2(0), s.order_purchase_timestamp)) AS ilk_tarih
    FROM ham.siparis_kalemleri AS k
    JOIN ham.siparisler AS s ON s.order_id = k.order_id
    GROUP BY k.seller_id
),
satici AS (
    SELECT st.seller_id, st.seller_zip_code_prefix, st.seller_state,
           LOWER(TRIM(st.seller_city)) AS sehir,
           COALESCE(i.ilk_tarih, '2016-09-01') AS kayit,
           ROW_NUMBER() OVER (ORDER BY COALESCE(i.ilk_tarih, '2016-09-01'), st.seller_id) AS sira
    FROM ham.saticilar AS st
    LEFT JOIN ilk_satis AS i ON i.seller_id = st.seller_id
)
INSERT INTO dbo.Saticilar (SaticiKodu, MagazaAdi, SehirID, PostaKodu, KayitTarihi)
SELECT x.seller_id,
       N'Mağaza ' + RIGHT('0000' + CAST(x.sira AS VARCHAR(10)), 4),
       sh.SehirID, x.seller_zip_code_prefix, x.kayit
FROM satici AS x
JOIN dbo.Eyaletler AS e  ON e.EyaletKodu = x.seller_state
JOIN dbo.Sehirler  AS sh ON sh.EyaletID = e.EyaletID AND sh.SehirAdi = x.sehir
ORDER BY x.sira;
PRINT N'Satıcılar aktarıldı.';
GO

/* ÜRÜNLER
   Olist ürün adı da vermiyor. */
WITH ilk_satis AS (
    SELECT k.product_id, MIN(TRY_CONVERT(DATETIME2(0), s.order_purchase_timestamp)) AS ilk_tarih
    FROM ham.siparis_kalemleri AS k
    JOIN ham.siparisler AS s ON s.order_id = k.order_id
    GROUP BY k.product_id
)
INSERT INTO dbo.Urunler (UrunKodu, KategoriID, UrunAdi, AgirlikGr, UzunlukCm, YukseklikCm,
                         GenislikCm, FotografSayisi, EklenmeTarihi)
SELECT u.product_id,
       kt.KategoriID,
       kt.KategoriAdiTR + N' - ' + LEFT(u.product_id, 6),
       TRY_CONVERT(INT, u.product_weight_g),
       TRY_CONVERT(INT, u.product_length_cm),
       TRY_CONVERT(INT, u.product_height_cm),
       TRY_CONVERT(INT, u.product_width_cm),
       TRY_CONVERT(TINYINT, u.product_photos_qty),
       COALESCE(i.ilk_tarih, '2016-09-01')
FROM ham.urunler AS u
JOIN dbo.Kategoriler AS kt
     ON kt.KategoriAdiPT = COALESCE(NULLIF(u.product_category_name, ''), 'sem_categoria')
LEFT JOIN ilk_satis AS i ON i.product_id = u.product_id
ORDER BY COALESCE(i.ilk_tarih, '2016-09-01');
PRINT N'Ürünler aktarıldı.';
GO

/* SATICI-ÜRÜN (İLAN) TABLOSU */
WITH satislar AS (
    SELECT k.seller_id, k.product_id,
           TRY_CONVERT(DECIMAL(10,2), k.price) AS fiyat,
           TRY_CONVERT(DATETIME2(0), s.order_purchase_timestamp) AS tarih,
           ROW_NUMBER() OVER (PARTITION BY k.seller_id, k.product_id
                              ORDER BY TRY_CONVERT(DATETIME2(0), s.order_purchase_timestamp) DESC) AS sira
    FROM ham.siparis_kalemleri AS k
    JOIN ham.siparisler AS s ON s.order_id = k.order_id
)
INSERT INTO dbo.SaticiUrunleri (SaticiID, UrunID, BirimFiyat, SonGuncelleme)
SELECT st.SaticiID, u.UrunID, x.fiyat, x.tarih
FROM satislar AS x
JOIN dbo.Saticilar AS st ON st.SaticiKodu = x.seller_id
JOIN dbo.Urunler   AS u  ON u.UrunKodu   = x.product_id
WHERE x.sira = 1;
PRINT N'Satıcı-ürün ilanları aktarıldı.';
GO

/* SİPARİŞLER */
INSERT INTO dbo.Siparisler (SiparisKodu, MusteriID, DurumID, SiparisTarihi, OnayTarihi,
                            KargoTarihi, TeslimTarihi, TahminiTeslimTarihi)
SELECT s.order_id,
       m.MusteriID,
       d.DurumID,
       TRY_CONVERT(DATETIME2(0), s.order_purchase_timestamp),
       TRY_CONVERT(DATETIME2(0), NULLIF(s.order_approved_at, '')),
       TRY_CONVERT(DATETIME2(0), NULLIF(s.order_delivered_carrier_date, '')),
       TRY_CONVERT(DATETIME2(0), NULLIF(s.order_delivered_customer_date, '')),
       TRY_CONVERT(DATE,         NULLIF(s.order_estimated_delivery_date, ''))
FROM ham.siparisler AS s
JOIN ham.musteriler        AS hm ON hm.customer_id = s.customer_id
JOIN dbo.Musteriler        AS m  ON m.MusteriKodu  = hm.customer_unique_id
JOIN dbo.SiparisDurumlari  AS d  ON d.DurumKodu    = s.order_status
ORDER BY TRY_CONVERT(DATETIME2(0), s.order_purchase_timestamp);
PRINT N'Siparişler aktarıldı.';
GO

/* SİPARİŞ KALEMLERİ
   Olist'te aynı üründen 3 adet alınınca 3 ayrı satır yazılmış.
   Bunları tek satırda birleştirip Adet = 3 yapıyoruz (GROUP BY). */
INSERT INTO dbo.SiparisKalemleri (SiparisID, KalemNo, SaticiUrunID, Adet, BirimFiyat,
                                  KargoUcreti, SonKargoTarihi)
SELECT sp.SiparisID,
       ROW_NUMBER() OVER (PARTITION BY sp.SiparisID
                          ORDER BY MIN(TRY_CONVERT(INT, k.order_item_id))),
       su.SaticiUrunID,
       COUNT(*),
       TRY_CONVERT(DECIMAL(10,2), k.price),
       SUM(TRY_CONVERT(DECIMAL(10,2), k.freight_value)),
       MAX(TRY_CONVERT(DATETIME2(0), k.shipping_limit_date))
FROM ham.siparis_kalemleri AS k
JOIN dbo.Siparisler     AS sp ON sp.SiparisKodu = k.order_id
JOIN dbo.Saticilar      AS st ON st.SaticiKodu  = k.seller_id
JOIN dbo.Urunler        AS u  ON u.UrunKodu     = k.product_id
JOIN dbo.SaticiUrunleri AS su ON su.SaticiID = st.SaticiID AND su.UrunID = u.UrunID
GROUP BY sp.SiparisID, su.SaticiUrunID, TRY_CONVERT(DECIMAL(10,2), k.price);
PRINT N'Sipariş kalemleri aktarıldı.';
GO

/* ÖDEMELER */
INSERT INTO dbo.Odemeler (SiparisID, SiraNo, OdemeTipiID, TaksitSayisi, Tutar)
SELECT sp.SiparisID,
       TRY_CONVERT(TINYINT, o.payment_sequential),
       ot.OdemeTipiID,
       TRY_CONVERT(TINYINT, o.payment_installments),
       TRY_CONVERT(DECIMAL(10,2), o.payment_value)
FROM ham.odemeler AS o
JOIN dbo.Siparisler   AS sp ON sp.SiparisKodu = o.order_id
JOIN dbo.OdemeTipleri AS ot ON ot.TipKodu     = o.payment_type;
PRINT N'Ödemeler aktarıldı.';
GO

/* YORUMLAR */
INSERT INTO dbo.Yorumlar (YorumKodu, SiparisID, Puan, Baslik, YorumMetni, OlusturmaTarihi, CevapTarihi)
SELECT y.review_id,
       sp.SiparisID,
       TRY_CONVERT(TINYINT, y.review_score),
       NULLIF(TRIM(y.review_comment_title), ''),
       NULLIF(TRIM(y.review_comment_message), ''),
       TRY_CONVERT(DATETIME2(0), y.review_creation_date),
       TRY_CONVERT(DATETIME2(0), NULLIF(y.review_answer_timestamp, ''))
FROM ham.yorumlar AS y
JOIN dbo.Siparisler AS sp ON sp.SiparisKodu = y.order_id;
PRINT N'Yorumlar aktarıldı.';
GO

/* SİPARİŞ DURUM GEÇMİŞİ
   LAG() = bir önceki satırdaki değer. Eski durumu böyle buluyoruz. */
WITH adimlar AS (
    SELECT sp.SiparisID, a.DurumID, a.Tarih, a.Sira
    FROM dbo.Siparisler AS sp
    CROSS APPLY (VALUES (1, sp.SiparisTarihi, 1),
                        (2, sp.OnayTarihi,    2),
                        (5, sp.KargoTarihi,   3),
                        (6, sp.TeslimTarihi,  4)) AS a (DurumID, Tarih, Sira)
    WHERE a.Tarih IS NOT NULL
),
son_adim AS (
    SELECT SiparisID, DurumID, Tarih,
           ROW_NUMBER() OVER (PARTITION BY SiparisID ORDER BY Sira DESC) AS rn
    FROM adimlar
),
tum_adimlar AS (
    SELECT SiparisID, DurumID, Tarih, Sira FROM adimlar
    UNION ALL
    SELECT sp.SiparisID, sp.DurumID, sa.Tarih, 5            -- son durum farklıysa ekle
    FROM dbo.Siparisler AS sp
    JOIN son_adim AS sa ON sa.SiparisID = sp.SiparisID AND sa.rn = 1
    WHERE sa.DurumID <> sp.DurumID
)
INSERT INTO dbo.SiparisDurumGecmisi (SiparisID, EskiDurumID, YeniDurumID, DegisimTarihi, Aciklama)
SELECT SiparisID,
       LAG(DurumID) OVER (PARTITION BY SiparisID ORDER BY Sira),
       DurumID,
       Tarih,
       N'Olist geçmiş verisinden aktarıldı'
FROM tum_adimlar
ORDER BY SiparisID, Sira;
PRINT N'Sipariş durum geçmişi aktarıldı.';
GO

/* STOK HAREKETLERİ
   Olist stok bilgisi vermiyor. Ama her satış gerçek bir stok çıkışıdır.
     GİRİŞ  : Her ilan için ilk satıştan 1 gün önce açılış stoğu.
                 Miktar = o ilanın toplam satışı + tampon (0-29 arası).
                 Tampon sabit bir formülle hesaplanır, her çalıştırmada aynıdır.
     SATIŞ  : Her sipariş kalemi, sipariş tarihinde stoktan düşer.
     İPTAL  : İptal / stokta yok siparişlerin ürünleri 1 gün sonra stoğa geri döner.
   Sonra her hareketten önceki ve sonraki stok kümülatif toplam ile
   hesaplanır:  SUM(...) OVER (... ORDER BY tarih)  = o ana kadarki toplam. */
WITH ham_hareket AS (
    -- Açılış stoğu girişi
    SELECT su.SaticiUrunID,
           CAST(1 AS TINYINT) AS HareketTipiID,
           SUM(k.Adet) + ABS(CHECKSUM(su.SaticiUrunID * 7919)) % 30 AS Miktar,
           CAST(NULL AS INT) AS SiparisID,
           DATEADD(DAY, -1, MIN(sp.SiparisTarihi)) AS Tarih,
           N'Açılış stoğu' AS Aciklama,
           0 AS TipSira
    FROM dbo.SaticiUrunleri AS su
    JOIN dbo.SiparisKalemleri AS k  ON k.SaticiUrunID = su.SaticiUrunID
    JOIN dbo.Siparisler       AS sp ON sp.SiparisID   = k.SiparisID
    GROUP BY su.SaticiUrunID

    UNION ALL
    -- Satışlar
    SELECT k.SaticiUrunID, 2, k.Adet, k.SiparisID, sp.SiparisTarihi,
           N'Sipariş ile satış', 1
    FROM dbo.SiparisKalemleri AS k
    JOIN dbo.Siparisler AS sp ON sp.SiparisID = k.SiparisID

    UNION ALL
    -- İptal / stokta yok siparişlerin iadesi
    SELECT k.SaticiUrunID, 3, k.Adet, k.SiparisID, DATEADD(DAY, 1, sp.SiparisTarihi),
           N'Sipariş iptal edildi, ürün stoğa döndü', 2
    FROM dbo.SiparisKalemleri AS k
    JOIN dbo.Siparisler AS sp ON sp.SiparisID = k.SiparisID
    WHERE sp.DurumID IN (7, 8)          -- 7 = Stokta Yok, 8 = İptal Edildi
),
kumulatif AS (
    SELECT h.*,
           SUM(h.Miktar * ht.Yon) OVER (PARTITION BY h.SaticiUrunID
                                        ORDER BY h.Tarih, h.TipSira, h.SiparisID
                                        ROWS UNBOUNDED PRECEDING) AS SonrakiStok,
           ht.Yon
    FROM ham_hareket AS h
    JOIN dbo.HareketTipleri AS ht ON ht.HareketTipiID = h.HareketTipiID
)
INSERT INTO dbo.StokHareketleri (SaticiUrunID, HareketTipiID, Miktar, OncekiStok, SonrakiStok,
                                 SiparisID, HareketTarihi, Kullanici, Aciklama)
SELECT SaticiUrunID, HareketTipiID, Miktar,
       SonrakiStok - Miktar * Yon,      -- önceki stok = sonraki - bu hareketin etkisi
       SonrakiStok,
       SiparisID, Tarih, N'olist_aktarim', Aciklama
FROM kumulatif
ORDER BY Tarih, TipSira, SaticiUrunID;
PRINT N'Stok hareketleri oluşturuldu.';
GO

-- Her ilanın güncel stoğu = son hareketten sonraki stok
WITH son AS (
    SELECT SaticiUrunID, SonrakiStok,
           ROW_NUMBER() OVER (PARTITION BY SaticiUrunID ORDER BY HareketTarihi DESC, HareketID DESC) AS rn
    FROM dbo.StokHareketleri
)
UPDATE su
SET su.StokMiktari = s.SonrakiStok
FROM dbo.SaticiUrunleri AS su
JOIN son AS s ON s.SaticiUrunID = su.SaticiUrunID AND s.rn = 1;
PRINT N'Güncel stoklar hesaplandı.';
GO

/* KONTROL */
SELECT t.name AS tablo, SUM(p.rows) AS satir_sayisi
FROM sys.tables AS t
JOIN sys.partitions AS p ON p.object_id = t.object_id AND p.index_id IN (0, 1)
WHERE SCHEMA_NAME(t.schema_id) = 'dbo'
GROUP BY t.name
ORDER BY t.name;
GO
