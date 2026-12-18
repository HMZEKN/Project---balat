# Project Balat

İstanbul'un Balat semtinden esinlenen, yürünebilir, gerçekçi bir 3D mahalle. Godot 4 ve GDScript ile yapıldı, Android (ARM64) için derlenir. Arayüz Türkçe, internet gerekmez.

## İndir

Son APK: [Releases](https://github.com/HMZEKN/Project---balat/releases/latest) sayfasındaki `ProjectBalat_V1.0.x.apk`.

Kurarken telefon "bilinmeyen kaynaklardan yükleme" izni isteyebilir.

## Neler var

- Yokuşlu ana cadde, meydan, sahil yolu, iskele ve Haliç kıyısı
- 55 birbirinden farklı bina (cumbalı, ahşap, tuğla, sıvalı), Balat renkleri
- Tabelalı ve kendi eşyaları olan 12 dükkan: kahvehane, bakkal, taş fırın, berber, kuyumcu, telefoncu, eczane, manav, kasap, çay ocağı, pastane, lokanta
- Su, sallanan tekneler, giden gelen vapur, martılar, karşı kıyıda cami silüetleri
- Arkada tepeye tırmanan mahalle evleri ve ağaçlar
- 30 dakikada bir gün: gün batımı, gece lambaları, yanan pencereler, ay ve yıldızlar
- 5 hava: güneşli, parçalı bulutlu, kapalı, yağmurlu, sisli (yağmurda zemin ıslanır)
- Saat ve hava menüden elle seçilir
- Birinci şahıs dokunmatik kontrol: sol joystick, sağda sürükleyerek bakış, koş, zıpla, eğil, kafa sallanması, takılınca başa dönüş
- Mini harita, saat, hava göstergesi, duraklatma menüsü
- Düşük / Orta / Yüksek / Ultra grafik, çözünürlük ölçeği, dinamik çözünürlük; ayarlar kaydedilir

Henüz olmayanlar CHANGELOG.md'nin "Sırada" bölümünde.

## Kontroller

| Telefon | Masaüstü | İş |
|---|---|---|
| Sol yarıda parmak | W A S D | Yürü |
| Sağ yarıda sürükle | Fare | Etrafa bak |
| KOŞ | Shift | Koş (açık/kapalı) |
| ZIPLA | Boşluk | Zıpla |
| EĞİL | C | Eğil (açık/kapalı) |
| ⏸ / Geri tuşu | Esc | Duraklat |

## Klasörler

```
scripts/core          oyun döngüsü, ayarlar, saat, kayıt (benzersiz ID'ler)
scripts/world         arazi, bina, sokak, dükkan, kıyı, arka plan üreticileri
scripts/environment   gökyüzü, güneş/ay, hava, canlı öğeler
scripts/player        oyuncu ve hareket
scripts/optimization  grafik ayarları, dinamik çözünürlük
ui                    menüler, HUD, mini harita, tema
shaders               cephe, pencere, zemin, su, gökyüzü, lamba
data                  mahalle planı (balat_v1.json), doku yuvaları
tests                 otomatik testler
tools                 doku indirici
```

Yeni bina, dükkan ya da sokak eklemek için `data/districts/balat_v1.json` düzenlenir; her öğe `BLT-...` biçiminde benzersiz bir ID alır.

## Derleme

Her `main` push'unda GitHub Actions (`.github/workflows/build.yml`):

1. Godot'u ve CC0 dokuları indirir
2. Projeyi içe aktarır, otomatik testleri çalıştırır
3. İmzalı APK'yı ve kaynak zip'ini çıkarır
4. Yazılımsal GPU ile ekran görüntüleri alır (`screenshots` dalı)
5. `v1.0.<numara>` adıyla Release yayınlar

Elle derlemek için: Godot 4.x, Android export şablonları, Android SDK (API 34) ve JDK 17 gerekir. `python3 tools/fetch_assets.py` ile dokuları indirin, sonra Godot'ta Proje > Dışa Aktar > Android.

Testleri çalıştırmak: `godot --headless --path . res://tests/test_runner.tscn`

## Dürüstlük notu

Bu proje gerçek bir telefonda denenmedi. FPS ölçülmedi. Ayrıntılar TEST_REPORT.md'de.
