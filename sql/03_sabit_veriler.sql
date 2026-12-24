USE ETicaretDB;
GO

-- Bölgeler (Brezilya'nın resmî 5 bölgesi)
INSERT INTO dbo.Bolgeler (BolgeAdi) VALUES -- nereye yazılacak
    (N'Kuzey'),        
    (N'Kuzeydoğu'),    
    (N'Orta-Batı'),    
    (N'Güneydoğu'),   
    (N'Güney');    
GO

-- Eyaletler (27 eyalet)
INSERT INTO dbo.Eyaletler (BolgeID, EyaletKodu, EyaletAdi)
SELECT b.BolgeID, v.Kod, v.Ad
FROM (VALUES
    ('AC', N'Acre',                N'Kuzey'),
    ('AP', N'Amapá',               N'Kuzey'),
    ('AM', N'Amazonas',            N'Kuzey'),
    ('PA', N'Pará',                N'Kuzey'),
    ('RO', N'Rondônia',            N'Kuzey'),
    ('RR', N'Roraima',             N'Kuzey'),
    ('TO', N'Tocantins',           N'Kuzey'),
    ('AL', N'Alagoas',             N'Kuzeydoğu'),
    ('BA', N'Bahia',               N'Kuzeydoğu'),
    ('CE', N'Ceará',               N'Kuzeydoğu'),
    ('MA', N'Maranhão',            N'Kuzeydoğu'),
    ('PB', N'Paraíba',             N'Kuzeydoğu'),
    ('PE', N'Pernambuco',          N'Kuzeydoğu'),
    ('PI', N'Piauí',               N'Kuzeydoğu'),
    ('RN', N'Rio Grande do Norte', N'Kuzeydoğu'),
    ('SE', N'Sergipe',             N'Kuzeydoğu'),
    ('DF', N'Distrito Federal',    N'Orta-Batı'),
    ('GO', N'Goiás',               N'Orta-Batı'),
    ('MT', N'Mato Grosso',         N'Orta-Batı'),
    ('MS', N'Mato Grosso do Sul',  N'Orta-Batı'),
    ('ES', N'Espírito Santo',      N'Güneydoğu'),
    ('MG', N'Minas Gerais',        N'Güneydoğu'),
    ('RJ', N'Rio de Janeiro',      N'Güneydoğu'),
    ('SP', N'São Paulo',           N'Güneydoğu'),
    ('PR', N'Paraná',              N'Güney'),
    ('RS', N'Rio Grande do Sul',   N'Güney'),
    ('SC', N'Santa Catarina',      N'Güney')
) AS v (Kod, Ad, BolgeAdi)
JOIN dbo.Bolgeler AS b ON b.BolgeAdi = v.BolgeAdi;
GO

-- Sipariş durumları (Olist'teki 8 durum). SiraNo = akıştaki sırası.
INSERT INTO dbo.SiparisDurumlari (DurumID, DurumKodu, DurumAdi, SiraNo) VALUES
    (1, 'created',     N'Oluşturuldu',       1),
    (2, 'approved',    N'Onaylandı',         2),
    (3, 'invoiced',    N'Faturalandı',       3),
    (4, 'processing',  N'Hazırlanıyor',      4),
    (5, 'shipped',     N'Kargoya Verildi',   5),
    (6, 'delivered',   N'Teslim Edildi',     6),
    (7, 'unavailable', N'Stokta Yok',        7),
    (8, 'canceled',    N'İptal Edildi',      8);
GO

-- Ödeme tipleri (Olist'teki 5 tip)
INSERT INTO dbo.OdemeTipleri (OdemeTipiID, TipKodu, TipAdi) VALUES
    (1, 'credit_card', N'Kredi Kartı'),
    (2, 'debit_card',  N'Banka Kartı'),
    (3, 'boleto',      N'Boleto (Ödeme Senedi)'),
    (4, 'voucher',     N'Hediye Çeki'),
    (5, 'not_defined', N'Belirtilmemiş');
GO

-- Stok hareket tipleri. Yon: +1 stok artırır, -1 stok azaltır.
INSERT INTO dbo.HareketTipleri (HareketTipiID, TipKodu, TipAdi, Yon) VALUES
    (1, 'GIRIS',       N'Stok Girişi (Satıcı ürün ekledi)',  1),
    (2, 'SATIS',       N'Satış (Siparişle çıkış)',          -1),
    (3, 'IPTAL_IADE',  N'İptal / İade (Stoğa geri dönüş)',   1),
    (4, 'DUZELTME_ART',N'Sayım Düzeltme (Artış)',            1),
    (5, 'DUZELTME_AZL',N'Sayım Düzeltme (Azalış / Fire)',   -1);
GO

PRINT N'Sabit veriler yüklendi.';
