#!/usr/bin/env python3
"""Unduh emoji-datasource-apple (gambar gaya Apple) dan salin ke assets/emoji/ (32px).
Dijalankan di GitHub Actions sebelum flutter pub get, atau manual: python3 tool/fetch_emoji.py
Kebutuhan: python3 + Pillow (di CI: sudo apt-get install -y python3-pil)."""
import json, os, shutil, sys, tarfile, tempfile, urllib.request

PKG = 'emoji-datasource-apple-15.1.2.tgz'
URL = 'https://registry.npmjs.org/emoji-datasource-apple/-/' + PKG
DEST = os.path.join(os.path.dirname(__file__), '..', 'assets', 'emoji')

tmp = tempfile.mkdtemp()
tgz = os.path.join(tmp, PKG)
print('mengunduh', URL)
urllib.request.urlretrieve(URL, tgz)
with tarfile.open(tgz) as t:
    t.extractall(tmp)
src = os.path.join(tmp, 'package', 'img', 'apple', '64')

os.makedirs(DEST, exist_ok=True)
try:
    from PIL import Image
    for f in os.listdir(src):
        if not f.endswith('.png'):
            continue
        im = Image.open(os.path.join(src, f)).convert('RGBA')
        im.resize((32, 32), Image.LANCZOS).save(os.path.join(DEST, f), optimize=True)
    print('emoji 32px tersimpan di', DEST)
except ImportError:
    # fallback: salin 64px apa adanya bila Pillow tak tersedia
    for f in os.listdir(src):
        if f.endswith('.png'):
            shutil.copy(os.path.join(src, f), os.path.join(DEST, f))
    print('PERINGATAN: Pillow tidak ada, memakai 64px (lebih besar)')
print('total file:', len(os.listdir(DEST)))
