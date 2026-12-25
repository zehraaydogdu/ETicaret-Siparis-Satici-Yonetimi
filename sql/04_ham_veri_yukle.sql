/* - CSV'deki veri "kirli" olabilir: boş hücreler, yanlış tarihler,
     tekrar eden satırlar... Bunları doğrudan asıl tablolara yüklemeye
     çalışırsak kurallarımız (CHECK, FK) hata verir ve yükleme durur.
   - Bu yüzden önce her şeyi METİN olarak "ham" isimli ayrı bir şemaya
     olduğu gibi alıyoruz.
   - Sonrasında bu ham veriyi temizleyip asıl tablolara aktaracacağız

   BULK INSERT parametreleri:
     FORMAT = 'CSV'       -> tırnak içindeki virgülleri doğru okur
     FIRSTROW = 2         -> 1. satır başlık (sütun adları), onu atla
     CODEPAGE = '65001'   -> dosya UTF-8; Portekizce harfler bozulmasın
     ROWTERMINATOR        -> satır sonu karakteri (0x0a = LF, 0x0d0a = CRLF)
     TABLOCK              -> tabloyu kilitleyip daha hızlı yükle  */

USE ETicaretDB;
GO

IF SCHEMA_ID(N'ham') IS NULL
    EXEC (N'CREATE SCHEMA ham');
GO

DROP TABLE IF EXISTS ham.musteriler, ham.konumlar, ham.siparisler, ham.siparis_kalemleri,
                     ham.odemeler, ham.yorumlar, ham.urunler, ham.saticilar, ham.kategori_ceviri;
GO

CREATE TABLE ham.musteriler (
    customer_id NVARCHAR(50), customer_unique_id NVARCHAR(50),
    customer_zip_code_prefix NVARCHAR(10), customer_city NVARCHAR(100), customer_state NVARCHAR(5));

CREATE TABLE ham.konumlar (
    geolocation_zip_code_prefix NVARCHAR(10), geolocation_lat NVARCHAR(30), geolocation_lng NVARCHAR(30),
    geolocation_city NVARCHAR(100), geolocation_state NVARCHAR(5));

CREATE TABLE ham.siparisler (
    order_id NVARCHAR(50), customer_id NVARCHAR(50), order_status NVARCHAR(20),
    order_purchase_timestamp NVARCHAR(30), order_approved_at NVARCHAR(30),
    order_delivered_carrier_date NVARCHAR(30), order_delivered_customer_date NVARCHAR(30),
    order_estimated_delivery_date NVARCHAR(30));

CREATE TABLE ham.siparis_kalemleri (
    order_id NVARCHAR(50), order_item_id NVARCHAR(10), product_id NVARCHAR(50), seller_id NVARCHAR(50),
    shipping_limit_date NVARCHAR(30), price NVARCHAR(20), freight_value NVARCHAR(20));

CREATE TABLE ham.odemeler (
    order_id NVARCHAR(50), payment_sequential NVARCHAR(10), payment_type NVARCHAR(20),
    payment_installments NVARCHAR(10), payment_value NVARCHAR(20));

CREATE TABLE ham.yorumlar (
    review_id NVARCHAR(50), order_id NVARCHAR(50), review_score NVARCHAR(10),
    review_comment_title NVARCHAR(MAX), review_comment_message NVARCHAR(MAX),
    review_creation_date NVARCHAR(30), review_answer_timestamp NVARCHAR(30));

CREATE TABLE ham.urunler (
    product_id NVARCHAR(50), product_category_name NVARCHAR(100), product_name_lenght NVARCHAR(10),
    product_description_lenght NVARCHAR(10), product_photos_qty NVARCHAR(10), product_weight_g NVARCHAR(10),
    product_length_cm NVARCHAR(10), product_height_cm NVARCHAR(10), product_width_cm NVARCHAR(10));

CREATE TABLE ham.saticilar (
    seller_id NVARCHAR(50), seller_zip_code_prefix NVARCHAR(10), seller_city NVARCHAR(100), seller_state NVARCHAR(5));

CREATE TABLE ham.kategori_ceviri (
    product_category_name NVARCHAR(100), product_category_name_english NVARCHAR(100));
GO

BULK INSERT ham.musteriler        FROM 'C:\OlistVeri\olist_customers_dataset.csv' -- tüm dosyayı tek seferde tabloya alma
    WITH (FORMAT = 'CSV', FIRSTROW = 2, CODEPAGE = '65001', ROWTERMINATOR = '0x0a', TABLOCK);
BULK INSERT ham.konumlar          FROM 'C:\OlistVeri\olist_geolocation_dataset.csv'
    WITH (FORMAT = 'CSV', FIRSTROW = 2, CODEPAGE = '65001', ROWTERMINATOR = '0x0a', TABLOCK);
BULK INSERT ham.siparisler        FROM 'C:\OlistVeri\olist_orders_dataset.csv'
    WITH (FORMAT = 'CSV', FIRSTROW = 2, CODEPAGE = '65001', ROWTERMINATOR = '0x0a', TABLOCK);
BULK INSERT ham.siparis_kalemleri FROM 'C:\OlistVeri\olist_order_items_dataset.csv'
    WITH (FORMAT = 'CSV', FIRSTROW = 2, CODEPAGE = '65001', ROWTERMINATOR = '0x0a', TABLOCK);
BULK INSERT ham.odemeler          FROM 'C:\OlistVeri\olist_order_payments_dataset.csv'
    WITH (FORMAT = 'CSV', FIRSTROW = 2, CODEPAGE = '65001', ROWTERMINATOR = '0x0a', TABLOCK);
BULK INSERT ham.yorumlar          FROM 'C:\OlistVeri\olist_order_reviews_dataset.csv'
    WITH (FORMAT = 'CSV', FIRSTROW = 2, CODEPAGE = '65001', ROWTERMINATOR = '0x0d0a', TABLOCK);
BULK INSERT ham.urunler           FROM 'C:\OlistVeri\olist_products_dataset.csv'
    WITH (FORMAT = 'CSV', FIRSTROW = 2, CODEPAGE = '65001', ROWTERMINATOR = '0x0a', TABLOCK);
BULK INSERT ham.saticilar         FROM 'C:\OlistVeri\olist_sellers_dataset.csv'
    WITH (FORMAT = 'CSV', FIRSTROW = 2, CODEPAGE = '65001', ROWTERMINATOR = '0x0a', TABLOCK);
BULK INSERT ham.kategori_ceviri   FROM 'C:\OlistVeri\product_category_name_translation.csv'
    WITH (FORMAT = 'CSV', FIRSTROW = 2, CODEPAGE = '65001', ROWTERMINATOR = '0x0d0a', TABLOCK);
GO


SELECT 'musteriler'        AS ham_tablo, COUNT(*) AS satir_sayisi FROM ham.musteriler        UNION ALL
SELECT 'konumlar',                       COUNT(*)                 FROM ham.konumlar          UNION ALL
SELECT 'siparisler',                     COUNT(*)                 FROM ham.siparisler        UNION ALL
SELECT 'siparis_kalemleri',              COUNT(*)                 FROM ham.siparis_kalemleri UNION ALL
SELECT 'odemeler',                       COUNT(*)                 FROM ham.odemeler          UNION ALL
SELECT 'yorumlar',                       COUNT(*)                 FROM ham.yorumlar          UNION ALL
SELECT 'urunler',                        COUNT(*)                 FROM ham.urunler           UNION ALL
SELECT 'saticilar',                      COUNT(*)                 FROM ham.saticilar         UNION ALL
SELECT 'kategori_ceviri',                COUNT(*)                 FROM ham.kategori_ceviri;
GO
