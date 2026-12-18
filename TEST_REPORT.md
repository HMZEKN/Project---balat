# Test Raporu

Son güncelleme: 18 Aralık 2026, sürüm v1.0.13 (ara sokaklar bir sonraki derlemede).

## Önce dürüst kısım

- **Gerçek bir telefonda denenmedi.** Elimde fiziksel cihaz yok. Hedef cihaz Redmi Note 12S'te nasıl çalıştığını bilmiyorum.
- **FPS ölçülmedi.** Bu raporda hiçbir FPS sayısı yok, çünkü ölçülmüş bir değer yok. Oyun içindeki FPS göstergesi (Grafik Ayarları > FPS göster) telefonda gerçek değeri gösterir.
- Ekran görüntüleri GitHub'ın Linux sunucusunda, yazılımsal Vulkan sürücüsüyle (lavapipe, Mobile renderer) alındı. Telefondaki görüntü renk, gölge ve performans bakımından farklı olabilir.
- APK imzalı ve kurulabilir biçimde derleniyor. Kurulumun bir telefonda başarılı olduğu doğrulanmadı.

## Otomatik testler

`tests/test_runner.gd`, her derlemede başsız (headless) Godot ile çalışır. Biri bile kalırsa derleme durur ve Release çıkmaz. v1.0.13 derlemesinde **51 testin 51'i geçti.** Ara sokaklar için 2 test daha eklendi.

| Alan | Test | Sonuç |
|---|---|---|
| Veri | Mahalle planı okunuyor, 12 işletme ve istenen 12 tür tanımlı | Geçti |
| Dünya | Mahalle hatasız kuruluyor, eksik doku yok | Geçti |
| Binalar | 55 bina (40-60 arası), her birinin benzersiz ID'si var, tekrar yok | Geçti |
| Binalar | Her binada çarpışma ve occluder var, havada duran yok, üst üste binen yok | Geçti |
| Binalar | En az 6 stil x kat çeşidi (11 çeşit var) | Geçti |
| Dükkanlar | 12 işletme dünyada yerleşik, hepsinin Türkçe tabelası var | Geçti |
| Detay | 22 sokak lambası, 15 canlı öğe (tekne, vapur, martı) | Geçti |
| Kayıt | Ana cadde (BLT-ST-01) ve vapur (BLT-FERRY-01) kayıtlı | Geçti |
| Bütçe | Toplam köşe sayısı 3.5 milyonun altında (yaklaşık 494 bin) | Geçti |
| Oyuncu | Başlangıçta zemin var, oyuncu yere oturuyor | Geçti |
| Oyuncu | Yürüme ~1.5 m/s, koşma ~5 m/s | Geçti |
| Oyuncu | Yokuşta kaymıyor, zıplıyor, eğiliyor, kaldırıma çıkıyor | Geçti |
| Oyuncu | Düşünce başlangıca dönüyor | Geçti |
| Zaman | 15 dakika = 12 oyun saati (gün 30 dakika) | Geçti |
| Hava | 5 hava durumu var, gece/gündüz geçişi, yağmurda zemin ıslanıyor | Geçti |
| Arayüz | Ayarlar diske kaydediliyor, menüler ve HUD oluşuyor | Geçti |
| Canlılar | 19 araç, 11 kedi, 27 güvercin; güvercin yaklaşınca sürüyle kaçıyor | Geçti |
| Park | Park kurulu, merdivenden terasa yürüyerek çıkılıyor | Geçti |
| Ses | Tüm ses dosyaları yükleniyor, döngüler dönüyor, 19 konumlu ses, ayak sesi | Geçti |
| Fotoğraf modu | Açılıyor, arayüz gizleniyor, filtre değişiyor, kapanıyor; gerçek oyunda ÇEK ile PNG kaydediliyor | Geçti |
| Ara sokaklar | İki sokak kurulu, ana caddeden merdivenli sokağa girilip sahanlığa çıkılıyor | Yeni |

## Ekran görüntüleri

Her derlemede oyun gerçekten çalıştırılıp 13 sahne çekilir (`screenshots` dalında `shots/`): menü, gündüz cadde, yokuş, meydan, sahil, iskele, kuş bakışı, gün batımı, gece cadde, gece sahil, yağmurlu cadde, sisli meydan ve oyun ekranı (HUD).

Bu görüntülerle bulunan ve düzeltilen hatalar:
- v1.0.5: dokunmatik butonlar ve joystick boyutsuz kalıyordu, telefonda hareket edilemezdi. v1.0.6'da düzeltildi.
- v1.0.5: menü paneli başlığın üstüne biniyordu. v1.0.6'da düzeltildi.
- v1.0.6: mahalle menüde ve havadan boşlukta duruyordu. v1.0.7'de arka tepe ve evler eklendi.

## Elle denenmesi gerekenler (telefonda)

- [ ] APK kuruluyor ve açılıyor
- [ ] Joystick ve sağ taraftaki bakış aynı anda çalışıyor
- [ ] Orta ayarda akıcılık (FPS göstergesine bakarak)
- [ ] Gece ve yağmurda performans
- [ ] Uygulamadan çıkıp dönünce oyun duraklıyor
- [ ] Geri tuşu: oyunda duraklatır, menüde çıkar
- [ ] Ayarlar uygulama kapatılıp açılınca korunuyor

## Bilinen eksikler

- Sesler sentezle üretildi; CI sunucusunda ses çıkışı olmadığı için kulakla dinlenmedi, yalnızca yüklenip çaldığı test edildi
- Yalnızca iki ara sokak var
- Arka plandaki uzak ağaçlar hâlâ basit yuvarlak kümeler
- Fotoğraf modu fotoğrafları uygulamanın kendi klasörüne kaydeder, telefon galerisinde görünmez
- Arka plandaki evler basit kutular; uzaktan bakmak için yapıldı
- Haritanın batı ucunda arka plan sert bitiyor, sis kısmen saklıyor
- APK boyutu küçültüldü (önceki 110 MB idi); yeni boyut derleme sonucunda yazılacak
