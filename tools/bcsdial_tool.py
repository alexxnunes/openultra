#!/usr/bin/env python3
"""
Open Ultra — Ferramenta aberta para desempacotar e empacotar Watchfaces BCSDIAL (.bin)
Compatível com Ultra5 / Ultra5 Pro (MActivePro / NJJ, display 240x294).

Uso:
  python3 tools/bcsdial_tool.py unpack mostrador.bin pasta_saida/
  python3 tools/bcsdial_tool.py pack pasta_editada/ saida.bin
"""

import io
import json
import os
import struct
import sys
from pathlib import Path
from PIL import Image


WIDGET_TYPES = {
    0x00: "background_rgb565",
    0x01: "time_date",
    0x02: "health_metric",
    0x03: "weekday_or_icon",
    0x05: "analog_hour_hand",
    0x06: "analog_minute_hand",
    0x07: "analog_second_hand",
    0x08: "preview_thumbnail",
    0x0A: "touch_shortcut",
    0x0C: "background_jpeg",
}


def rgb565_to_rgba(v: int, a: int = 255):
    r = ((v >> 11) & 0x1F) * 255 // 31
    g = ((v >> 5) & 0x3F) * 255 // 63
    b = (v & 0x1F) * 255 // 31
    return (r, g, b, a)


def rgba_to_rgb565(r: int, g: int, b: int) -> int:
    return ((r & 0xF8) << 8) | ((g & 0xFC) << 3) | (b >> 3)


def decode_fmt0(raw: bytes, w: int, h: int) -> Image.Image:
    im = Image.new("RGBA", (w, h), (0, 0, 0, 255))
    px = im.load()
    idx = 0
    for y in range(h):
        for x in range(w):
            if idx + 1 < len(raw):
                v = (raw[idx] << 8) | raw[idx + 1]
                px[x, y] = rgb565_to_rgba(v, 255)
            idx += 2
    return im


def decode_fmt1(raw: bytes, w: int, h: int) -> Image.Image:
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = im.load()
    ends = [
        (raw[r * 3] << 16) | (raw[r * 3 + 1] << 8) | raw[r * 3 + 2]
        for r in range(h)
    ]
    body = raw[h * 3 :]
    prev = 0
    for y, end in enumerate(ends):
        x = 0
        p = prev
        while p < end and x < w:
            op = body[p]
            cnt = body[p + 1]
            if op == 3:  # transparent
                x += cnt
                p += 2
            elif op == 1:  # solid run
                v = (body[p + 2] << 8) | body[p + 3]
                c = rgb565_to_rgba(v, 255)
                for _ in range(cnt):
                    if x < w:
                        px[x, y] = c
                    x += 1
                p += 4
            elif op == 0:  # literal run
                p += 2
                for _ in range(cnt):
                    v = (body[p] << 8) | body[p + 1]
                    if x < w:
                        px[x, y] = rgb565_to_rgba(v, 255)
                    x += 1
                    p += 2
            elif op == 2:  # anti-aliased alpha run (t in 1..99 = % transparency)
                v = (body[p + 2] << 8) | body[p + 3]
                p += 4
                for _ in range(cnt):
                    t = body[p]
                    a = max(0, min(255, (100 - t) * 255 // 100))
                    if x < w:
                        px[x, y] = rgb565_to_rgba(v, a)
                    x += 1
                    p += 1
            else:
                break
        prev = end
    return im


def decode_fmt3(raw: bytes) -> Image.Image:
    jlen = (raw[2] << 8) | raw[3]
    return Image.open(io.BytesIO(raw[4 : 4 + jlen])).convert("RGBA")


def decode_fmt8(raw: bytes, w: int, h: int) -> Image.Image:
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = im.load()
    idx = 0
    for y in range(h):
        for x in range(w):
            if idx + 2 < len(raw):
                a = raw[idx]
                v = (raw[idx + 1] << 8) | raw[idx + 2]
                px[x, y] = rgb565_to_rgba(v, a)
            idx += 3
    return im


def encode_fmt0(im: Image.Image) -> bytes:
    rgba = im.convert("RGBA")
    w, h = rgba.size
    out = bytearray(w * h * 2)
    px = rgba.load()
    dst = 0
    for y in range(h):
        for x in range(w):
            r, g, b, _ = px[x, y]
            v = rgba_to_rgb565(r, g, b)
            out[dst] = (v >> 8) & 0xFF
            out[dst + 1] = v & 0xFF
            dst += 2
    return bytes(out)


def encode_fmt1(im: Image.Image, alpha_threshold: int = 64) -> bytes:
    rgba = im.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()
    row_ends = []
    body = bytearray()
    for y in range(h):
        row = []
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < alpha_threshold:
                row.append(None)
            else:
                row.append(rgba_to_rgb565(r, g, b))
        x = 0
        while x < w:
            v = row[x]
            if v is None:
                run = 1
                while x + run < w and run < 255 and row[x + run] is None:
                    run += 1
                body.extend([0x03, run])
                x += run
            else:
                same = 1
                while x + same < w and same < 255 and row[x + same] == v:
                    same += 1
                if same >= 3:
                    body.extend([0x01, same, (v >> 8) & 0xFF, v & 0xFF])
                    x += same
                else:
                    lit = [v]
                    run = 1
                    while x + run < w and run < 255:
                        nxt = row[x + run]
                        if nxt is None:
                            break
                        if (
                            x + run + 2 < w
                            and row[x + run + 1] == nxt
                            and row[x + run + 2] == nxt
                        ):
                            break
                        lit.append(nxt)
                        run += 1
                    body.extend([0x00, run])
                    for c in lit:
                        body.extend([(c >> 8) & 0xFF, c & 0xFF])
                    x += run
        row_ends.append(len(body))

    header = bytearray(h * 3)
    for i, v in enumerate(row_ends):
        header[i * 3] = (v >> 16) & 0xFF
        header[i * 3 + 1] = (v >> 8) & 0xFF
        header[i * 3 + 2] = v & 0xFF
    return bytes(header + body)


def encode_fmt3(im: Image.Image, quality: int = 86) -> bytes:
    buf = io.BytesIO()
    # subsampling=2 no Pillow corresponde a YUV 4:2:0 exigido pelo Ultra5!
    im.convert("RGB").save(buf, format="JPEG", quality=quality, subsampling=2)
    jpg = buf.getvalue()
    aligned = (4 + len(jpg) + 3) & ~3
    out = bytearray(aligned)
    out[2] = (len(jpg) >> 8) & 0xFF
    out[3] = len(jpg) & 0xFF
    out[4 : 4 + len(jpg)] = jpg
    return bytes(out)


def encode_fmt8(im: Image.Image) -> bytes:
    rgba = im.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()
    out = bytearray(w * h * 3)
    dst = 0
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            v = rgba_to_rgb565(r, g, b)
            out[dst] = a
            out[dst + 1] = (v >> 8) & 0xFF
            out[dst + 2] = v & 0xFF
            dst += 3
    return bytes(out)


def unpack_bin(bin_path: Path, out_dir: Path):
    data = bin_path.read_bytes()
    if len(data) < 0x104 or data[:7] != b"BCSDIAL" or data[-4:] != b"BCBC":
        raise ValueError("Arquivo não é um contêiner BCSDIAL válido")

    wt = struct.unpack_from("<I", data, 0x22)[0]
    it = struct.unpack_from("<I", data, 0x26)[0]
    base = 0x100 + wt + it
    if base > len(data) - 4 or wt % 16 != 0 or it % 12 != 0:
        raise ValueError("Cabeçalho BCSDIAL corrompido ou tabelas fora dos limites")

    out_dir.mkdir(parents=True, exist_ok=True)
    img_dir = out_dir / "images"
    img_dir.mkdir(exist_ok=True)

    widgets = []
    for i in range(wt // 16):
        w = data[0x100 + i * 16 : 0x100 + (i + 1) * 16]
        x, y, width = struct.unpack_from("<HHH", w, 2)
        widgets.append(
            {
                "index": i,
                "type": w[0],
                "type_name": WIDGET_TYPES.get(w[0], f"0x{w[0]:02X}"),
                "img_start": w[1],
                "x": x,
                "y": y,
                "width": width,
                "align": w[10],
                "spacing": w[11],
                "field": w[12],
                "count": w[13],
                "extra_b8_b9": [w[8], w[9]],
                "extra_b14_b15": [w[14], w[15]],
            }
        )

    images_meta = []
    n_imgs = it // 12
    for i in range(n_imgs):
        w, h, rel, fmt = struct.unpack_from("<HHII", data, 0x100 + wt + i * 12)
        entry = {"index": i, "width": w, "height": h, "format": fmt, "file": None}
        if w > 0 and h > 0:
            off = base + rel
            slice_raw = data[off : len(data) - 4]
            fname = f"img_{i:03d}_fmt{fmt}_{w}x{h}.png"
            try:
                if fmt == 0:
                    im = decode_fmt0(slice_raw[: w * h * 2], w, h)
                elif fmt == 1:
                    im = decode_fmt1(slice_raw, w, h)
                elif fmt == 3:
                    im = decode_fmt3(slice_raw)
                elif fmt == 8:
                    im = decode_fmt8(slice_raw[: w * h * 3], w, h)
                else:
                    im = None
                if im is not None:
                    im.save(img_dir / fname)
                    entry["file"] = f"images/{fname}"
            except Exception as exc:
                entry["error"] = str(exc)
        images_meta.append(entry)

    meta = {
        "source_file": bin_path.name,
        "magic": data[:21].decode("ascii", errors="ignore"),
        "header_flags_0x15_0x16": [data[0x15], data[0x16]],
        "dial_id_0x20_0x21": [data[0x20], data[0x21]],
        "widgets": widgets,
        "images": images_meta,
    }
    (out_dir / "layout.json").write_text(json.dumps(meta, indent=2), encoding="utf-8")
    print(f"OK: desempacotado em {out_dir} ({len(widgets)} widgets, {n_imgs} imagens)")


def pack_dir(src_dir: Path, out_bin: Path):
    meta = json.loads((src_dir / "layout.json").read_text(encoding="utf-8"))
    widgets_raw = []
    for w in meta["widgets"]:
        buf = bytearray(16)
        buf[0] = w["type"] & 0xFF
        buf[1] = w["img_start"] & 0xFF
        struct.pack_into("<HHH", buf, 2, w["x"], w["y"], w["width"])
        buf[8], buf[9] = w.get("extra_b8_b9", [0, 0])
        buf[10] = w.get("align", 0) & 0xFF
        buf[11] = w.get("spacing", 0) & 0xFF
        buf[12] = w.get("field", 0) & 0xFF
        buf[13] = w.get("count", 1) & 0xFF
        buf[14], buf[15] = w.get("extra_b14_b15", [0, 0])
        widgets_raw.append(bytes(buf))

    img_blobs = []
    img_table_entries = []
    cursor = 0
    src_root = src_dir.resolve()
    for item in meta["images"]:
        w, h, fmt = item["width"], item["height"], item["format"]
        fpath = item.get("file")
        if not fpath or w == 0 or h == 0:
            img_table_entries.append((0, 0, 0, 0))
            continue
        img_path = (src_root / fpath).resolve()
        if not img_path.is_relative_to(src_root):
            raise ValueError(f"Caminho de imagem fora do diretório base: {fpath}")
        im = Image.open(img_path).convert("RGBA")
        if im.size != (w, h):
            im = im.resize((w, h), Image.Resampling.LANCZOS)
        if fmt == 0:
            blob = encode_fmt0(im)
        elif fmt == 1:
            blob = encode_fmt1(im, alpha_threshold=0 if (w == 240 and h == 294) else 64)
        elif fmt == 3:
            blob = encode_fmt3(im)
        elif fmt == 8:
            blob = encode_fmt8(im)
        else:
            raise ValueError(f"Formato não suportado para empacotar: fmt={fmt}")
        img_table_entries.append((w, h, cursor, fmt))
        img_blobs.append(blob)
        cursor += len(blob)

    wt = len(widgets_raw) * 16
    it = len(img_table_entries) * 12
    data_base = 0x100 + wt + it
    total_no_footer = data_base + cursor
    out = bytearray([0xFF] * 0x100)

    magic = meta.get("magic", "BCSDIAL20261220120000").encode("ascii")[:21]
    out[: len(magic)] = magic
    flags = meta.get("header_flags_0x15_0x16", [0xFF, 0xFF])
    out[0x15], out[0x16] = flags[0] & 0xFF, flags[1] & 0xFF
    dial_id = meta.get("dial_id_0x20_0x21", [0x5E, 0x2C])
    out[0x20], out[0x21] = dial_id[0] & 0xFF, dial_id[1] & 0xFF
    struct.pack_into("<I", out, 0x22, wt)
    struct.pack_into("<I", out, 0x26, it)
    struct.pack_into("<I", out, 0x40, total_no_footer)

    for w in widgets_raw:
        out.extend(w)
    for w, h, rel, fmt in img_table_entries:
        out.extend(struct.pack("<HHII", w, h, rel, fmt))
    for blob in img_blobs:
        out.extend(blob)
    out.extend(b"BCBC")

    out_bin.parent.mkdir(parents=True, exist_ok=True)
    out_bin.write_bytes(out)
    print(f"OK: empacotado {out_bin} ({len(out)} bytes)")


if __name__ == "__main__":
    if len(sys.argv) < 4 or sys.argv[1] not in ("unpack", "pack"):
        print(__doc__)
        sys.exit(1)
    cmd = sys.argv[1]
    if cmd == "unpack":
        unpack_bin(Path(sys.argv[2]), Path(sys.argv[3]))
    else:
        pack_dir(Path(sys.argv[2]), Path(sys.argv[3]))
