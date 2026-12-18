# Varlık Lisansları

Project Balat'taki tüm kaynaklar ya projede sıfırdan üretildi ya da CC0 (kamu malı) lisanslı.

## Dokular (Poly Haven, CC0 1.0)

Derleme sırasında `tools/fetch_assets.py` ile indirilir, `assets/textures/` altına konur. Liste derleme sunucusunun seçtiği son hâldir (`chosen.json`).

| Yuva | Doku | Yazar | Lisans | Kaynak | Çözünürlük |
|---|---|---|---|---|---|
| `plaster` | White Stucco | Amal Kumar | CC0 1.0 | https://polyhaven.com/a/white_stucco | 2k |
| `plaster2` | Concrete Layers 02 | Rob Tuytel | CC0 1.0 | https://polyhaven.com/a/concrete_layers_02 | 1k |
| `brick` | Cracked Concrete Wall | Dimitrios Savva, Rico Cilliers | CC0 1.0 | https://polyhaven.com/a/cracked_concrete_wall | 2k |
| `cobble` | Cobblestone Floor 04 | Rob Tuytel | CC0 1.0 | https://polyhaven.com/a/cobblestone_floor_04 | 2k |
| `roof` | Clay Roof Tiles 02 | Amal Kumar | CC0 1.0 | https://polyhaven.com/a/clay_roof_tiles_02 | 1k |
| `wood_paint` | Wood Peeling Paint Weathered | Rob Tuytel, Dimitrios Savva | CC0 1.0 | https://polyhaven.com/a/wood_peeling_paint_weathered | 1k |
| `wood` | Brown Planks 03 | Rob Tuytel | CC0 1.0 | https://polyhaven.com/a/brown_planks_03 | 1k |
| `stone` | Medieval Blocks 06 | Rob Tuytel | CC0 1.0 | https://polyhaven.com/a/medieval_blocks_06 | 1k |
| `concrete` | Gravel Concrete 03 | Charlotte Baglioni | CC0 1.0 | https://polyhaven.com/a/gravel_concrete_03 | 1k |
| `paving` | Floor Pattern 02 | Rob Tuytel | CC0 1.0 | https://polyhaven.com/a/floor_pattern_02 | 1k |
| `asphalt` | Asphalt 02 | Rob Tuytel | CC0 1.0 | https://polyhaven.com/a/asphalt_02 | 1k |
| `metal` | Rusty Metal 02 | Rob Tuytel | CC0 1.0 | https://polyhaven.com/a/rusty_metal_02 | 1k |
| `grass` | Brown Mud Leaves 01 | Rob Tuytel | CC0 1.0 | https://polyhaven.com/a/brown_mud_leaves_01 | 1k |
| `soil` | Forest Ground 03 | Rob Tuytel | CC0 1.0 | https://polyhaven.com/a/forrest_ground_03 | 1k |
| `fabric` | Denim Fabric 02 | Rob Tuytel | CC0 1.0 | https://polyhaven.com/a/denmin_fabric_02 | 1k |

CC0 lisansı atıf istemez; yine de yazarlar burada anılmıştır.

## Projede üretilenler

- Tüm binalar, cumbalar, dükkanlar, sokak eşyaları, tekneler, vapur, martılar, ağaçlar ve arka plan evleri kodla üretilir (`scripts/world/`).
- Gökyüzü, su, cephe, pencere, lamba, ıslak zemin ve uzak ışık shader'ları elle yazıldı (`shaders/`).
- Tüm sesler (rüzgâr, deniz, yağmur, şehir uğultusu, martı, vapur düdüğü, ayak sesleri, çay kaşığı, makas, kedi, güvercin) `tools/make_sounds.py` ile sayısal sentezle üretildi (`assets/sounds/`). Kayıt ya da dış ses dosyası kullanılmadı. CC0 olarak verilir.
- Yaprak kümesi dokusu (`assets/textures/foliage/leaf_cluster.png`) `tools/make_foliage.py` ile kodla çizildi. Dış görsel kullanılmadı. CC0 olarak verilir.
- Uygulama ikonu (`icon.svg`) projede çizildi.
- Tabelalar, menü ve HUD metinleri Godot'un yerleşik yazı tipiyle çizilir.

## Motor

- Godot Engine 4.x, MIT lisansı. Godot'un yerleşik yazı tipi ve üçüncü taraf bileşenlerinin lisansları motorla birlikte gelir: https://godotengine.org/license

Projede ücretli, lisansı belirsiz ya da başka bir oyundan alınmış hiçbir varlık yoktur.
