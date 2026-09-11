# Servis Yönetim Sistemi — Ürün Yol Haritası ve Claude Code Promptları

## 1. Kapsam ve Hedef

Bu artık tek bir servis firması için kişisel bir araç değil, **birden fazla servis firmasına satılabilecek** bir ürün. Aktörler:

- **Firma admini** — öğrenci ve rota yönetimi yapar
- **Şoför** — kendine atanan rotayı görür, navigasyon yapar
- *(ileride)* **Veli** — çocuğunun servisini takip eder

## 2. Mimari Kararlar

| Bileşen | Seçim | Neden |
|---|---|---|
| Backend & veritabanı | **Supabase** (Postgres + Auth + Row Level Security + Storage) | Sıfırdan backend yazmadan hızlı kurulur; çok-firmalı veri izolasyonu RLS ile native desteklenir; ücretsiz katman prototip/pilot için yeterli |
| Uygulama | **Tek Flutter uygulaması**, rol bazlı arayüz (admin görünümü / şoför görünümü) | Var olan Flutter deneyimini kullanır, tek codebase, tek APK |
| Harita / adres | **flutter_map** + **OpenStreetMap** tile'ları | Tamamen ücretsiz, API key/kart gerekmiyor |
| Adres → koordinat | **OpenStreetMap Nominatim** | Ücretsiz geocoding, kart gerekmiyor |
| Rota optimizasyonu | **OSRM** (açık kaynak yönlendirme motoru, genel demo sunucusu) | Ücretsiz, kart gerekmiyor — Google Directions API'nin kartlı ön ödeme gerektirmesi nedeniyle bu alternatife geçildi |
| Şoför navigasyonu | Google Maps'e **deep link** (çoklu durak linki) | API key gerekmiyor, sadece harici Maps uygulamasını açıyor — tamamen ücretsiz |
| Kimlik doğrulama | **Supabase Auth** (e-posta + şifre) | Hazır altyapı; rol bilgisi ayrı bir tabloda tutulur |
| Dağıtım | Android APK (yan yükleme) + ileride Flutter Web (admin tarayıcıdan erişsin) | Mağaza onay sürecine takılmadan hızlı demo/pilot |

**Not:** Bu yığın hız ve **sıfır maliyet** için optimize edilmiş bir *prototip/pilot* yığını — hiçbir bileşen kart/faturalandırma gerektirmiyor. OSRM'in genel demo sunucusu ağır ticari kullanım için resmi olarak önerilmiyor ve kullanım limitleri var; gerçek müşteri sayısı artınca (Faz 7) kendi OSRM sunucunu barındırmayı ya da bütçe uygunsa Google Directions API'ye geçmeyi değerlendirebilirsin.

## 3. Veri Modeli (özet)

- `companies` — id, ad, iletişim, plan
- `app_users` — id, auth_user_id, company_id, rol (`admin` / `soför`), ad, telefon
- `students` — id, company_id, ad_soyad, adres_metni, lat, lng, veli_telefon, not
- `routes` — id, company_id, ad (örn. "Rota A"), gun (Pzt–Cuma), soför_id
- `route_stops` — id, route_id, student_id, sira_no
- `attendance_logs` — id, route_stop_id, tarih, durum (bindi / binmedi / geldi), zaman_damgasi

**RLS mantığı:** her tablo `company_id`'ye göre filtrelenir — bir kullanıcı sadece kendi firmasının verisini görür/değiştirir. Şoförler ek olarak sadece kendilerine atanmış `routes`/`route_stops`'u görebilir.

## 4. Fazlı Yol Haritası + Promptlar

Her fazı sırayla, bir öncekini bitirmeden atlamadan uygula — her faz bir öncekinin üzerine inşa ediliyor. Promptları olduğu gibi Claude Code'a yapıştırabilirsin.

---

### Faz 0 — Supabase Şema Kurulumu

**Amaç:** Veritabanı iskeletini ve güvenlik kurallarını kurmak.

```
BAĞLAM: Yeni bir Supabase projesi kuracağız (supabase.com üzerinden ücretsiz proje
oluşturulduğu varsayılıyor; proje URL ve anon key .env dosyasında olacak).

GÖREV:
1. Şu tabloları oluşturan bir SQL migration dosyası yaz: companies, app_users,
   students, routes, route_stops, attendance_logs (alanlar için aşağıdaki
   veri modelini kullan):
   - companies(id, name, contact_info, plan)
   - app_users(id, auth_user_id, company_id, role[admin|driver], full_name, phone)
   - students(id, company_id, full_name, address_text, lat, lng, guardian_phone, note)
   - routes(id, company_id, name, day_of_week, driver_id)
   - route_stops(id, route_id, student_id, sequence_no)
   - attendance_logs(id, route_stop_id, date, status[picked_up|not_picked_up|absent], timestamp)
2. Her tabloya company_id bazlı Row Level Security politikaları ekle: bir
   kullanıcı sadece kendi company_id'sine ait satırları görebilsin/değiştirebilsin.
   Şoförler ek olarak sadece kendilerine atanmış routes/route_stops'u görebilsin.
3. Migration dosyasını /supabase/migrations klasörüne koy, supabase CLI ile
   nasıl çalıştırılacağını adım adım anlat.
4. Test için 2 sahte firma + her birine birer admin/şoför kullanıcısı ekleyen
   bir seed script yaz.

TESLİMAT: SQL dosyaları + çalıştırma adımları + kısa özet.
```

---

### Faz 1 — Flutter Proje İskeleti ve Giriş Akışı

**Amaç:** Uygulamanın temeli, giriş ekranı, role göre yönlendirme.

```
BAĞLAM: Flutter projesi. Backend Supabase (supabase_flutter paketi, .env'den
URL/anon key okunacak).

TEKNOLOJİ: Flutter (Dart), supabase_flutter, state management için önerini söyle
(provider ya da riverpod).

İŞLEVSEL GEREKSİNİMLER:
1. Giriş ekranı: e-posta + şifre ile Supabase Auth üzerinden giriş.
2. Giriş sonrası app_users tablosundan kullanıcının rolünü çek.
3. Role göre yönlendirme: admin ise "Yönetim Paneli", şoför ise "Rotalarım"
   ana ekranına.
4. Her iki ekranda da üstte sabit "Çıkış Yap" butonu.
5. Oturum durumu uygulama yeniden açıldığında hatırlansın.

TESLİMAT: Çalışan proje + auth akışının seed'deki test kullanıcılarıyla nasıl
test edileceği.
```

---

### Faz 2 — Firma Admin Paneli (Öğrenci ve Rota Yönetimi)

**Amaç:** Adminin öğrenci ekleyip rota oluşturabildiği ekranlar.

```
BAĞLAM: Faz 1 tamamlandı. Bu görevler admin rolündeki kullanıcının göreceği
ekranlar için.

İŞLEVSEL GEREKSİNİMLER:
1. "Öğrenciler" sekmesi: firmanın öğrencilerini listele (ad soyad + adres),
   arama çubuğu, + Öğrenci Ekle formu (ad soyad, adres metni — girilince
   OpenStreetMap Nominatim API'sine (https://nominatim.openstreetmap.org/search)
   istek atıp otomatik lat/lng bul; Nominatim kullanım politikası gereği
   isteklere bir User-Agent header ekle ve saniyede 1'den fazla istek atma),
   düzenle/sil. Bulunamazsa admin lat/lng'yi manuel de girebilsin.
2. "Rotalar" sekmesi: rota oluştur (ad, gün seçimi Pzt-Cuma), rotaya mevcut
   öğrenci listesinden öğrenci ekle/çıkar, sırayı sürükle-bırak ile manuel
   değiştirebilme (otomatik optimizasyon Faz 4'te eklenecek, şimdilik manuel
   de yeterli).
3. Rotaya şoför ata: app_users içinden rol=driver olanları listele, seç.
4. Tüm işlemler Supabase'e yazılsın; RLS sayesinde sadece bu firmanın verisi
   görünmeli — bunu gerçek testle doğrula (iki farklı firma hesabıyla dene).

TESLİMAT: Çalışan admin paneli ekranları + kısa test senaryosu.
```

---

### Faz 3 — Şoför Uygulaması (Rota Görüntüleme ve Navigasyon)

**Amaç:** Şoförün kendine atanan rotayı seçip haritada açabilmesi.

```
BAĞLAM: Faz 1-2 tamamlandı. Şimdi şoför rolündeki kullanıcının ekranları.

İŞLEVSEL GEREKSİNİMLER:
1. "Rotalarım" ekranı: bugünün gününe uygun, bu şoföre atanmış rotaları listele.
2. Rotaya dokununca: öğrencileri sıra numarasıyla listele (ad soyad + adres),
   her birinin yanında "bindi" işaretleme kontrolü.
3. "Google Maps'te Aç" butonu: rotadaki durakları sırayla içeren bir Google
   Maps çoklu-durak deep link'i oluştur
   (https://www.google.com/maps/dir/?api=1&destination=...&waypoints=...)
   ve harici Google Maps uygulamasını aç.
4. "Bindi" işaretlenen öğrenciler attendance_logs tablosuna zaman damgasıyla
   kaydedilsin.
5. Rotadaki tüm öğrenciler işaretlendiğinde "Rota tamamlandı" bildirimi göster.

TESLİMAT: Çalışan şoför akışı + sahte bir rota üzerinden test adımları.
```

---

### Faz 4 — Otomatik Rota Optimizasyonu

**Amaç:** Manuel sıralama yerine en uygun sırayı otomatik hesaplamak.

```
BAĞLAM: Rotalar şu an admin tarafından manuel sıralanıyor, bunu otomatikleştireceğiz.
Kart/API key gerektiren bir servis KULLANMA — ücretsiz OSRM demo sunucusunu
kullanacağız (https://router.project-osrm.org).

İŞLEVSEL GEREKSİNİMLER:
1. Admin panelindeki rota düzenleme ekranına "Otomatik Optimize Et" butonu ekle.
2. Butona basınca: rotadaki öğrencilerin lat/lng'lerini alıp OSRM'in "trip"
   servisine (GET /trip/v1/driving/{lon,lat;lon,lat;...}?roundtrip=false)
   istek at, dönen optimize edilmiş durak sırasını route_stops.sequence_no
   alanlarına yaz.
3. Bu isteği doğrudan Flutter'dan (client'tan) atabilirsin — API key olmadığı
   için gizlenecek bir sır yok, Supabase Edge Function'a gerek yok.
4. Hata durumunda (sunucu limiti, geçersiz koordinat vb.) admine anlaşılır bir
   hata mesajı göster, mevcut manuel sırayı bozma.
5. Kod içine bir yorum/not ekle: "OSRM demo sunucusu genel kullanıma açık ve
   ücretsizdir ama ağır/yoğun ticari kullanım için resmi olarak önerilmez;
   gerçek kullanıcı sayısı artarsa kendi OSRM sunucumuzu barındırmayı düşün."

TESLİMAT: Admin panelindeki entegrasyon + test adımları.
```

---

### Faz 5 — Basit Raporlama

**Amaç:** Adminin bindi/inmedi geçmişini görebilmesi.

```
İŞLEVSEL GEREKSİNİMLER:
1. Admin panelinde "Raporlar" sekmesi: tarih seçici, seçilen tarihte hangi
   öğrencinin hangi rotada bindiğini/binmediğini tablo halinde göster.
2. Öğrenci bazlı "son 30 gün devamsızlık" özeti (kaç gün binmedi).
3. Opsiyonel: basit CSV export butonu.

TESLİMAT: Çalışan raporlama ekranı.
```

---

### Faz 6 — Demo / Pilot Paketi (kod değil, hazırlık)

Bu faz Claude Code prompt'u değil, satışa çıkmadan önceki hazırlık listesi:

- 2-3 sahte firma + gerçekçi öğrenci verisiyle demo senaryosu hazırla
- KVKK aydınlatma metni taslağı (öğrenci/veli verisi için — gerçek kullanıma açmadan önce bir uzmana/avukata göstermen gerekir, bu konuda Claude sana hukuki tavsiye veremez)
- Fiyatlandırma taslağı: öğrenci başı/ay mı, sabit firma paketi mi, şoför başı mı — hangisi seçilirse seçilsin net olsun
- Kısa bir demo videosu/ekran kaydı çek

### Faz 7 — İleri Seviye (opsiyonel, satış sonrası / ölçek)

- Veli takip uygulaması + bildirimler ("servis 5 dk uzaklıkta")
- Canlı GPS takip (şoförün gerçek zamanlı konumu)
- Ödeme/faturalama entegrasyonu (örn. iyzico)
- OSRM demo sunucusu yerine kendi OSRM sunucunu barındırmak ya da (bütçe uygunsa) Google Directions API'ye geçmek — kullanıcı sayısı arttıkça demo sunucunun limitleri yetersiz kalabilir
- Kendi optimizasyon algoritmanı yazmak (nearest-neighbor + 2-opt) — hem OSRM'e bağımlılığı azaltır hem CV'de daha güçlü bir hikaye olur

## 5. Dikkat Edilmesi Gerekenler

- **KVKK:** öğrenci adı + adres + konum kişisel veri; reşit olmayanlar için ekstra hassasiyet gerekir. Veli onay süreci ve veri saklama politikası ürünleşmeden önce netleşmeli — bu bir hukuki konu, kesin cevabı bir uzmandan almalısın.
- **Çok kiracılılık güvenliği:** RLS politikalarını mutlaka gerçek testle doğrula — bir firma admini başka firmanın verisini asla görmemeli. Bu, satış öncesi en kritik güven meselesi.
- **OSRM/Nominatim kullanım limitleri:** ikisi de ücretsiz genel sunucular, ağır/yoğun kullanım için resmi olarak önerilmiyor (özellikle Nominatim saniyede 1 istek sınırı koyuyor). Demo/pilot ölçeğinde sorun çıkarmaz; gerçek çok-firmalı kullanıma geçerken kendi sunucunu barındırmayı düşün.
- **Satış gerçeği:** Ürün teknik olarak bitse bile asıl zorluk hâlâ dolu bir pazarda (Servis Rotam, Serviscan, Yolport, vitaRoute gibi) müşteri bulmak. Bir pilot firma bulman (tanıdık, yerel, hâlâ Excel/kağıtla çalışan biri) büyük fark yaratır.

## 6. Sonraki Adım

Faz 0'ın promptunu Claude Code'a yapıştırarak başla. Her fazı bitirdikçe sırayla bir sonrakini ver.
