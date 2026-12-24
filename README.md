# E-Ticaret Sipariş ve Satıcı Yönetim Sistemi

Veritabanı Yönetim Sistemleri dersi projesi. Microsoft SQL Server üzerinde, çok satıcılı bir e-ticaret pazar yerinin siparişlerini, satıcılarını ve **stok hareketlerini** yöneten ilişkisel veritabanı.

## Veri seti
[Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) (Kaggle, CC BY-NC-SA 4.0).
Yaklaşık 100 bin gerçek (anonimleştirilmiş) sipariş, 2016–2018.
CSV dosyaları lisans ve boyut nedeniyle depoda yoktur; Kaggle'dan indirip `data/` klasörüne açın.

## Kurulum sırası
`sql/` klasöründeki dosyaları numara sırasıyla çalıştırın (SSMS veya `sqlcmd`):

| Dosya | Ne yapar |
|---|---|
| `01_veritabani.sql` | `ETicaretDB` veritabanını oluşturur |
| `02_tablolar.sql` | 19 tabloyu, anahtarları ve kısıtları oluşturur |
| `03_sabit_veriler.sql` | Bölge, eyalet, durum, ödeme ve hareket tiplerini doldurur |
| `04_ham_veri_yukle.sql` | 9 Olist CSV dosyasını `ham` şemasına olduğu gibi yükler (`C:\OlistVeri`) |
| `05_veri_aktar.sql` | Ham veriyi temizleyip asıl tablolara aktarır, stok hareketlerini üretir |
| `06_fonksiyonlar.sql` | 3 skaler + 3 tablo döndüren fonksiyon (sipariş toplamı, satıcı cirosu, stok geçmişi…) |
| `07_viewler.sql` | 7 rapor view'ı (satıcı karnesi, kritik stok, aylık satış, eyalet satış…) |
| `08_triggerlar.sql` | 6 trigger: satışta stok düşme, iptalde stok iadesi, durum geçmişi, değişiklik logu, silme engelleri |
| `09_prosedurler.sql` | 6 prosedür: sipariş oluştur/ilerlet/iptal, stok ekle, sayım düzelt, fiyat güncelle (transaction'lı) |
| `10_senaryo_stok_takibi.sql` | Sunum senaryosu: stok artış/azalışlarının adım adım canlı gösterimi |
| `11_indexler.sql` | 12 index (1 filtreli) + öncesi/sonrası okuma ölçümü (ör. 1865 → 21 sayfa) |
| `12_roller_yetkiler.sql` | 4 rol (Yönetici, Müşteri Hizmetleri, Satıcı, Analist), deneme kullanıcıları ve yetki testleri |

> Not: `08_triggerlar.sql` mutlaka `05_veri_aktar.sql`'den **sonra** çalıştırılmalı; aksi hâlde geçmiş siparişler stoğu ikinci kez düşer.

## Yönetim paneli (Flask web uygulaması)
Veritabanı kurulduktan sonra proje klasöründe:
```
pip install -r requirements.txt
python app/uygulama.py
```
Panel tarayıcıda `http://localhost:5000` adresinde açılır. Sayfalar: Genel Bakış, Satıcılar, Yeni Sipariş, Sipariş Yönetimi, Stok Takibi, Kayıtlar.

| Dosya | Görevi |
|---|---|
| `app/uygulama.py` | Flask sunucusu: her adres (sayfa) için bir Python fonksiyonu |
| `app/veritabani.py` | SQL Server bağlantısı, sorgu ve prosedür çağırma |
| `app/hesaplar.py` | Giriş hesapları ve rolleri (şifreler SHA-256 özeti olarak) |
| `app/templates/*.html` | Sayfaların HTML şablonları (Jinja) |
| `app/static/stil.css` | Görünüm |
| `app/static/animasyonlar.js` | Market arabası, stok rafı, kargo kamyoneti animasyonları |

Panel bir giriş ekranıyla açılır; 4 hesap veritabanındaki 4 role bağlıdır ve her işlem `EXECUTE AS USER` ile o rolün yetkileriyle çalışır.
Panel tablolara doğrudan yazmaz; okurken view/fonksiyon, değiştirirken prosedür kullanır.

## Tablo grupları
- **Konum:** Bolgeler, Eyaletler, Sehirler, PostaKodlari
- **Kişiler:** Musteriler, Saticilar
- **Ürün / Stok:** Kategoriler, Urunler, SaticiUrunleri, HareketTipleri, StokHareketleri
- **Sipariş:** SiparisDurumlari, Siparisler, SiparisKalemleri, SiparisDurumGecmisi
- **Ödeme / Yorum:** OdemeTipleri, Odemeler, Yorumlar
- **Denetim:** DegisiklikLog
