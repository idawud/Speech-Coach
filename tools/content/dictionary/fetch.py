"""Downloads the pinned Open English WordNet release (dev-side only).

    python -m tools.content.dictionary.fetch               # download and verify
    python -m tools.content.dictionary.fetch --print-hash  # print its SHA-256

The file goes to tools/content/dictionary/data/ (gitignored). Stdlib only.
"""

from __future__ import annotations

import argparse
import hashlib
import shutil
import sys
import urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
DATA_DIR = HERE / "data"
RELEASE = "2025-edition"
FILE_NAME = "english-wordnet-2025.xml.gz"
SOURCE_URL = (
    f"https://github.com/globalwordnet/english-wordnet/releases/download/{RELEASE}/{FILE_NAME}"
)
SOURCE_SHA256 = "9ca6d1dcb75f822fdd66617f7d9da48142ace38dd544d6ad5e2feca1674ad3fe"


class FetchError(Exception):
    """The download does not match the pinned hash."""


def sha256_of(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            digest.update(block)
    return digest.hexdigest()


def download(dest: Path, url: str = SOURCE_URL) -> Path:
    """Downloads [url] to [dest] (through a ``.part`` file) without checking it."""
    dest.parent.mkdir(parents=True, exist_ok=True)
    part = dest.with_name(dest.name + ".part")
    with urllib.request.urlopen(url, timeout=120) as response, part.open("wb") as out:
        shutil.copyfileobj(response, out)
    part.replace(dest)
    return dest


def fetch(dest: Path = DATA_DIR / FILE_NAME, sha256: str = SOURCE_SHA256) -> Path:
    """Returns the pinned release at [dest], downloading it if needed.

    Raises [FetchError], and removes the file, when the SHA-256 does not match.
    """
    if not (dest.exists() and sha256_of(dest) == sha256):
        download(dest)
        actual = sha256_of(dest)
        if actual != sha256:
            dest.unlink()
            raise FetchError(f"{dest.name}: SHA-256 is {actual}, expected {sha256}")
    return dest


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Fetch Open English WordNet")
    parser.add_argument("--dest", type=Path, default=DATA_DIR / FILE_NAME)
    parser.add_argument("--print-hash", action="store_true", help="print the SHA-256 (to pin it)")
    args = parser.parse_args(argv)
    if args.print_hash:
        if not args.dest.exists():
            download(args.dest)
        print(sha256_of(args.dest))
        return 0
    try:
        print(fetch(args.dest))
    except FetchError as e:
        print(f"fetch FAILED: {e}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
