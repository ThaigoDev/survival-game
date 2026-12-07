"""Remove segmentos APP1/APP2 (EXIF, perfil ICC) de JPEGs, soltos ou embutidos em .glb.
O carregador de JPEG do Godot falha com o perfil ICC que o Blender grava nas texturas de cor.
Uso: python tools/strip_jpeg_meta.py arquivo.jpg|arquivo.glb ..."""
import json, struct, sys


def strip(data: bytes) -> bytes:
    if data[:2] != b"\xff\xd8":
        return data
    out = bytearray(b"\xff\xd8")
    i = 2
    while i < len(data):
        if data[i] != 0xFF:
            break
        m = data[i + 1]
        if m == 0xDA:              # início dos dados da imagem: copia o resto
            out += data[i:]
            return bytes(out)
        L = int.from_bytes(data[i + 2:i + 4], "big")
        if m not in (0xE1, 0xE2):
            out += data[i:i + 2 + L]
        i += 2 + L
    return data


def fix_glb(path):
    b = open(path, "rb").read()
    jlen = struct.unpack("<I", b[12:16])[0]
    j = json.loads(b[20:20 + jlen])
    bin_start = 20 + jlen + 8
    blen = struct.unpack("<I", b[20 + jlen:24 + jlen])[0]
    binary = b[bin_start:bin_start + blen]
    img_views = {im["bufferView"] for im in j.get("images", []) if im.get("mimeType") == "image/jpeg" and "bufferView" in im}
    if not img_views:
        return False
    new_bin = bytearray()
    for idx, bv in enumerate(j["bufferViews"]):
        chunk = binary[bv.get("byteOffset", 0):bv.get("byteOffset", 0) + bv["byteLength"]]
        if idx in img_views:
            chunk = strip(chunk)
        while len(new_bin) % 4:
            new_bin += b"\x00"
        bv["byteOffset"] = len(new_bin)
        bv["byteLength"] = len(chunk)
        new_bin += chunk
    while len(new_bin) % 4:
        new_bin += b"\x00"
    j["buffers"][0]["byteLength"] = len(new_bin)
    js = json.dumps(j, separators=(",", ":")).encode()
    while len(js) % 4:
        js += b" "
    total = 12 + 8 + len(js) + 8 + len(new_bin)
    out = b"glTF" + struct.pack("<II", 2, total) + struct.pack("<I", len(js)) + b"JSON" + js
    out += struct.pack("<I", len(new_bin)) + b"BIN\x00" + bytes(new_bin)
    open(path, "wb").write(out)
    return True


for p in sys.argv[1:]:
    if p.lower().endswith(".glb"):
        print(p, "glb", fix_glb(p))
    elif p.lower().endswith((".jpg", ".jpeg")):
        d = open(p, "rb").read()
        s = strip(d)
        if s != d:
            open(p, "wb").write(s)
        print(p, "jpg", len(d) - len(s), "bytes removidos")
