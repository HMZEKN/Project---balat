#!/usr/bin/env python3
"""Poly Haven'dan (CC0) doku indirir ve Godot içe aktarma ayarlarını yazar.

Çıktılar:
  assets/textures/ph/<yuva>/{albedo,normal,rough,ao}.jpg (+ .import)
  assets/textures/ph/chosen.json  -> seçilen varlıklar, yazarlar, lisans
Ağ yalnızca CI'da (GitHub Actions) vardır; yerel geliştirme ortamında çalışmayabilir.
"""
import json, os, sys, time, urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
API = "https://api.polyhaven.com"
UA = {"User-Agent": "ProjectBalat-CI/1.0 (asset fetch for CC0 textures)"}
OUT = os.path.join(ROOT, "assets", "textures", "ph")

MAPS = {  # hedef dosya -> Poly Haven harita adları (öncelik sırasıyla)
    "albedo": ["Diffuse", "diff", "Color"],
    "normal": ["nor_gl", "Normal"],
    "rough": ["Rough", "rough"],
    "ao": ["AO", "ao"],
}

IMPORT_TMPL = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://{path}"

[params]

compress/mode=2
compress/high_quality=false
compress/lossy_quality=0.7
compress/hdr_compression=1
compress/normal_map={normal}
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/fix_alpha_border=true
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit={limit}
detect_3d/compress_to=0
"""


# APK boyutu için: renk dokusu tam çözünürlükte, normal en fazla 1024,
# pürüzlülük ve AO (düşük frekanslı) en fazla 512 piksel olarak içe aktarılır.
SIZE_LIMIT = {"albedo": 0, "normal": 1024, "rough": 512, "ao": 512}


def write_import(path, dst):
    rel = os.path.relpath(path, ROOT).replace(os.sep, "/")
    open(path + ".import", "w").write(IMPORT_TMPL.format(
        path=rel, normal=1 if dst == "normal" else 0, limit=SIZE_LIMIT.get(dst, 0)))


def get(url, binary=False, tries=4):
    for i in range(tries):
        try:
            req = urllib.request.Request(url, headers=UA)
            with urllib.request.urlopen(req, timeout=60) as r:
                data = r.read()
                return data if binary else json.loads(data)
        except Exception as e:  # noqa
            print(f"  ! {url}: {e}", file=sys.stderr)
            time.sleep(2 + i * 3)
    raise RuntimeError("indirilemedi: " + url)


def score(aid, info, want, avoid):
    text = " ".join([aid, info.get("name", "")] + info.get("tags", []) + info.get("categories", [])).lower()
    s = 0
    for i, w in enumerate(want):
        if w in text:
            s += 10 - i
    for a in avoid:
        if a in text:
            s -= 12
    return s


def main():
    cfg = json.load(open(os.path.join(ROOT, "data", "asset_slots.json"), encoding="utf-8"))
    os.makedirs(OUT, exist_ok=True)
    chosen_path = os.path.join(OUT, "chosen.json")
    chosen = json.load(open(chosen_path)) if os.path.exists(chosen_path) else {}
    catalog = None
    used = set()
    for slot, spec in cfg["textures"].items():
        d = os.path.join(OUT, slot)
        prev = chosen.get(slot)
        if prev and (not spec["pin"] or prev["id"] == spec["pin"]) and all(
                os.path.exists(os.path.join(d, f + ".jpg")) for f in ("albedo", "normal")):
            print(f"[önbellek] {slot}: {prev['id']}")
            used.add(prev["id"])
            continue
        aid = spec["pin"]
        if not aid:
            if catalog is None:
                catalog = get(API + "/assets?t=textures")
                print(f"katalog: {len(catalog)} doku")
            ranked = sorted(catalog.items(), key=lambda kv: (
                score(kv[0], kv[1], spec["want"], spec["avoid"]), kv[1].get("download_count", 0)), reverse=True)
            for cand, info in ranked:
                if cand not in used:
                    aid = cand
                    break
        used.add(aid)
        info = get(f"{API}/info/{aid}")
        files = get(f"{API}/files/{aid}")
        os.makedirs(d, exist_ok=True)
        got = {}
        for dst, names in MAPS.items():
            for nm in names:
                m = next((files[k] for k in files if k.lower() == nm.lower()), None)
                if not m:
                    continue
                res = spec["res"] if spec["res"] in m else sorted(m.keys())[0]
                fmt = m[res].get("jpg") or m[res].get("png")
                if not fmt:
                    continue
                ext = "jpg" if "jpg" in m[res] else "png"
                path = os.path.join(d, f"{dst}.{ext}")
                open(path, "wb").write(get(fmt["url"], binary=True))
                rel = os.path.relpath(path, ROOT).replace(os.sep, "/")
                write_import(path, dst)
                got[dst] = ext
                break
        chosen[slot] = {
            "id": aid, "name": info.get("name", aid), "authors": list(info.get("authors", {}).keys()),
            "license": "CC0 1.0", "source": f"https://polyhaven.com/a/{aid}", "maps": got, "res": spec["res"],
        }
        print(f"[indirildi] {slot}: {aid} {got}")
        json.dump(chosen, open(chosen_path, "w"), indent=1, ensure_ascii=False)
    json.dump(chosen, open(chosen_path, "w"), indent=1, ensure_ascii=False)
    # önbellekten gelenler dahil tüm içe aktarma ayarlarını güncel tut
    for slot in cfg["textures"]:
        for dst, ext in chosen.get(slot, {}).get("maps", {}).items():
            path = os.path.join(OUT, slot, f"{dst}.{ext}")
            if os.path.exists(path):
                write_import(path, dst)
    missing = [s for s in cfg["textures"] if "albedo" not in chosen.get(s, {}).get("maps", {})]
    if missing:
        print("EKSİK:", missing)
        sys.exit(1)


if __name__ == "__main__":
    main()
