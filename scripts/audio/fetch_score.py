"""Fetch only the sampled notes in the score. VSCO 2 CE, CC0."""
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha1
import json
from pathlib import Path
import subprocess
from urllib.parse import quote

ROOT = 'https://raw.githubusercontent.com/sgossner/VSCO-2-CE/440300901dfe9275fd84e0b7763af1f8443ae62e/'
CACHE = Path("build/score")
CACHE.mkdir(exist_ok=True, parents=True)


def fetch(item):
    key, (remote, digest) = item
    wav = CACHE / (key + ".wav")
    if not wav.exists():
        subprocess.run(["curl", "-fsSL", "--retry", "2", "--max-time", "50",
                        ROOT + quote(remote), "-o", str(wav)], check=True)
    data = wav.read_bytes()
    if sha1(f"blob {len(data)}\0".encode() + data).hexdigest() != digest:
        raise ValueError(f"Bad sample: {key}")


if __name__ == "__main__":
    with ThreadPoolExecutor(5) as pool:
        list(pool.map(fetch, json.loads(Path(__file__).with_name("score_sources.json").read_text()).items()))
