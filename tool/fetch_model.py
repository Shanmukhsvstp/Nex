"""Stage the pinned speaker model atomically. Never run by the app."""
import hashlib
from pathlib import Path
import shutil
import sys
import tempfile
import urllib.request

URL = ("https://huggingface.co/MCplayer/voxblink2_samresnet100_ft/resolve/"
       "main/models/voxblink2_samresnet100_ft/avg_model.onnx")
SHA = '0d92ee34668d8eb24a02df4e7869fd4bde661220a137e045f29e4a0c85eb4004'
target = Path(__file__).resolve().parents[1] / 'assets/voice/avg_model.onnx'


def verified(path):
    digest = hashlib.sha256()
    with path.open('rb') as stream:
        for block in iter(lambda: stream.read(1048576), b''):
            digest.update(block)
    return digest.hexdigest() == SHA


if not target.exists() or not verified(target):
    source = (open(sys.argv[1], 'rb') if len(sys.argv) > 1
              else urllib.request.urlopen(URL, timeout=120))
    with source, tempfile.TemporaryDirectory(dir=target.parent.parent) as tmp:
        staged = Path(tmp) / target.name
        with staged.open('wb') as out:
            shutil.copyfileobj(source, out)
        if not verified(staged):
            sys.exit("Wrong model checksum. No changes made.")
        staged.replace(target)
print('Verified', target)
