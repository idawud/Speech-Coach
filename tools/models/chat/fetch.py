"""Fetch and verify the Chat models, and write their manifest.

Speech recognition is sherpa-onnx's int8 export of Moonshine base English (MIT). The
upstream archive and every file in it that the app uses are pinned by SHA-256 below.
The optional conversation model is Qwen2.5-1.5B-Instruct, Q4_K_M GGUF (Apache-2.0),
pinned by SHA-256 too. Everything is written to a cache folder outside git:

    <cache>/upstream/<archive>          as downloaded
    <cache>/moonshine-base-en-int8/     the files the app uses (host tests, the spike)
    <cache>/qwen2.5-1.5b-instruct-q4_k_m/   the conversation model (--llm only, 1.1 GB)
    <cache>/upstream-llm/<file>         a file downloaded by hand, used before downloading
    <cache>/release/                    the same files under their release asset names,
                                        with SHA256SUMS, ready to publish

    python -m tools.models.chat.fetch                    # download, verify, unpack
    python -m tools.models.chat.fetch --llm              # also the conversation model
    python -m tools.models.chat.fetch --write-manifest   # also assets/models/chat_manifest.json

The manifest points at the planned release `chat-models-v1`. This script uploads
nothing: publishing is the owner's decision (docs/chat-spike.md).
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import shutil
import sys
import tarfile
import urllib.request
from collections.abc import Callable
from dataclasses import dataclass
from pathlib import Path

RELEASE = "chat-models-v1"
REPO = "idawud/UK-Pronunciation-Coach-models"
MODEL = "moonshine-base-en-int8"
MANIFEST = Path("assets/models/chat_manifest.json")
LLM_MODEL = "qwen2.5-1.5b-instruct-q4_k_m"


@dataclass(frozen=True)
class Pin:
    """A file and what it must hash to."""

    name: str
    sha256: str
    size: int


# Pinned 2026-12-05 from our own download: upstream publishes no digest for this asset.
ARCHIVE_URL = (
    "https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/"
    "sherpa-onnx-moonshine-base-en-int8.tar.bz2"
)
ARCHIVE = Pin(
    "sherpa-onnx-moonshine-base-en-int8.tar.bz2",
    "21870cecaa2e44e4e2bf63e02d1072bed183ccd10284871353bd9d24dad14e5e",
    250807309,
)
ARCHIVE_ROOT = "sherpa-onnx-moonshine-base-en-int8"

# LICENSE travels with the model, as the MIT licence asks.
FILES = (
    Pin(
        "preprocess.onnx",
        "ffa630d395c5ccf76f5d4954be5b882df76aaf6491519ec01fd82ea7a3819fb2",
        14077290,
    ),
    Pin(
        "encode.int8.onnx",
        "7e38770f776f2e5583a53b052936005df2ba5c833d7e09c2a5fd796b94bf73e2",
        50311494,
    ),
    Pin(
        "uncached_decode.int8.onnx",
        "c01f4b35093bcac20d352d23a75a539e772964579f9d024a90e5e6f09cae9987",
        122120451,
    ),
    Pin(
        "cached_decode.int8.onnx",
        "2db74e51cedf64a8b1be3c8192e0bb5e4923af0e90bd9e87f8e8771873f8ea03",
        99983837,
    ),
    Pin("tokens.txt", "1165c2aeb9f72f457a83be2d459a09054f27490acd9b41bd43794dfd25e296ea", 436688),
    Pin("LICENSE", "29f60769d1779eb7e196d96b8d2dd471d0263cf8200c79e55c0c00183971ee1b", 1071),
)


# The conversation model: Qwen/Qwen2.5-1.5B-Instruct-GGUF at the commit below (model
# card: license apache-2.0, checked 2026-12-06). Hashes are the LFS digests Hugging
# Face lists, confirmed on our own download.
LLM_COMMIT = "91cad51170dc346986eccefdc2dd33a9da36ead9"
LLM_BASE_URL = f"https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF/resolve/{LLM_COMMIT}"
LLM_FILES = (
    Pin(
        "qwen2.5-1.5b-instruct-q4_k_m.gguf",
        "6a1a2eb6d15622bf3c96857206351ba97e1af16c30d7a74ee38970e434e9407e",
        1117320736,
    ),
    Pin(
        "LICENSE",
        "832dd9e00a68dd83b3c3fb9f5588dad7dcf337a0db50f7d9483f310cd292e92e",
        11343,
    ),
)


def default_cache() -> Path:
    """`CHAT_MODEL_CACHE`, or `~/.cache/speech-coach/chat-models`."""
    env = os.environ.get("CHAT_MODEL_CACHE")
    return Path(env) if env else Path.home() / ".cache" / "speech-coach" / "chat-models"


def sha256_of(path: Path) -> str:
    """Hex SHA-256 of a file, read in 1 MiB chunks."""
    digest = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def matches(path: Path, pin: Pin) -> bool:
    """Whether [path] is exactly the pinned file."""
    return path.is_file() and path.stat().st_size == pin.size and sha256_of(path) == pin.sha256


def download(url: str, dest: Path) -> None:
    """Downloads [url] to [dest] atomically."""
    tmp = dest.with_name(dest.name + ".part")
    with urllib.request.urlopen(url) as response, tmp.open("wb") as out:  # noqa: S310
        shutil.copyfileobj(response, out)
    tmp.replace(dest)


def asset_name(file: str, model: str = MODEL) -> str:
    """Flat release asset name of one of the model's files."""
    return f"{model}-{file}"


def build_manifest(files: tuple[Pin, ...] = FILES, llm_files: tuple[Pin, ...] = LLM_FILES) -> dict:
    """The contents of `assets/models/chat_manifest.json`."""
    base = f"https://github.com/{REPO}/releases/download/{RELEASE}"
    entries = [
        {
            "name": f.name,
            "kind": kind,
            "model": model,
            "url": f"{base}/{asset_name(f.name, model)}",
            "sha256": f.sha256,
            "size": f.size,
        }
        for kind, model, pins in (("asr", MODEL, files), ("llm", LLM_MODEL, llm_files))
        for f in pins
    ]
    return {"release": RELEASE, "files": entries}


def manifest_text(files: tuple[Pin, ...] = FILES, llm_files: tuple[Pin, ...] = LLM_FILES) -> str:
    """[build_manifest] as written to disk."""
    return json.dumps(build_manifest(files, llm_files), indent=2) + "\n"


def fetch(
    cache: Path,
    downloader: Callable[[str, Path], None] = download,
    archive: Pin = ARCHIVE,
    files: tuple[Pin, ...] = FILES,
    url: str = ARCHIVE_URL,
) -> Path:
    """Makes `<cache>/<model>/` and `<cache>/release/` hold the verified files.

    Returns the model folder. Raises ValueError when anything does not match its pin.
    """
    model_dir = cache / MODEL
    if not all(matches(model_dir / f.name, f) for f in files):
        packed = cache / "upstream" / archive.name
        packed.parent.mkdir(parents=True, exist_ok=True)
        if not matches(packed, archive):
            print(f"downloading {archive.name} ({archive.size / 1e6:.0f} MB)")
            downloader(url, packed)
            if not matches(packed, archive):
                packed.unlink()
                raise ValueError(f"{archive.name}: does not match its pinned SHA-256")
        _unpack(packed, model_dir, files)
    release = cache / "release"
    release.mkdir(parents=True, exist_ok=True)
    for f in files:
        target = release / asset_name(f.name)
        if not matches(target, f):
            shutil.copyfile(model_dir / f.name, target)
    kept = [ln for ln in _sum_lines(release) if f"  {LLM_MODEL}-" in ln]
    sums = "".join(f"{f.sha256}  {asset_name(f.name)}\n" for f in files)
    (release / "SHA256SUMS").write_text(sums + "".join(kept), encoding="utf-8", newline="\n")
    return model_dir


def _sum_lines(release: Path) -> list[str]:
    """The lines of `<release>/SHA256SUMS`, none when it does not exist yet."""
    sums = release / "SHA256SUMS"
    return sums.read_text(encoding="utf-8").splitlines(keepends=True) if sums.exists() else []


def fetch_llm(
    cache: Path,
    downloader: Callable[[str, Path], None] = download,
    files: tuple[Pin, ...] = LLM_FILES,
    base_url: str = LLM_BASE_URL,
) -> Path:
    """Makes `<cache>/<llm model>/` and `<cache>/release/` hold the verified files.

    Returns the model folder. Raises ValueError when a file does not match its pin
    (the bad download is removed).
    """
    model_dir = cache / LLM_MODEL
    model_dir.mkdir(parents=True, exist_ok=True)
    release = cache / "release"
    release.mkdir(parents=True, exist_ok=True)
    for f in files:
        target = model_dir / f.name
        # A file already downloaded by hand can be put in `<cache>/upstream-llm/`.
        placed = cache / "upstream-llm" / f.name
        if not matches(target, f) and matches(placed, f):
            shutil.copyfile(placed, target)
        if not matches(target, f):
            print(f"downloading {f.name} ({f.size / 1e6:.0f} MB)")
            downloader(f"{base_url}/{f.name}", target)
            if not matches(target, f):
                target.unlink()
                raise ValueError(f"{f.name}: does not match its pinned SHA-256")
        staged = release / asset_name(f.name, LLM_MODEL)
        if not matches(staged, f):
            shutil.copyfile(target, staged)
    lines = [ln for ln in _sum_lines(release) if f"  {LLM_MODEL}-" not in ln]
    lines += [f"{f.sha256}  {asset_name(f.name, LLM_MODEL)}\n" for f in files]
    (release / "SHA256SUMS").write_text("".join(lines), encoding="utf-8", newline="\n")
    return model_dir


def _unpack(packed: Path, model_dir: Path, files: tuple[Pin, ...]) -> None:
    """Writes only the pinned members, under names we choose."""
    model_dir.mkdir(parents=True, exist_ok=True)
    with tarfile.open(packed, "r:bz2") as tar:
        for f in files:
            try:
                member = tar.getmember(f"{ARCHIVE_ROOT}/{f.name}")
                source = tar.extractfile(member)
            except KeyError:
                source = None
            if source is None:
                raise ValueError(f"{f.name}: not in the archive")
            target = model_dir / f.name
            with source, target.open("wb") as out:
                shutil.copyfileobj(source, out)
            if not matches(target, f):
                target.unlink()
                raise ValueError(f"{f.name}: does not match its pinned SHA-256")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Fetch and verify the Chat models")
    parser.add_argument("--cache", type=Path, default=default_cache())
    parser.add_argument("--root", type=Path, default=Path("."), help="repository root")
    parser.add_argument("--write-manifest", action="store_true")
    parser.add_argument("--llm", action="store_true", help="also the conversation model (1.1 GB)")
    parser.add_argument("--no-download", action="store_true", help="only write the manifest")
    args = parser.parse_args(argv)
    if args.write_manifest:
        path = args.root / MANIFEST
        path.write_text(manifest_text(), encoding="utf-8", newline="\n")
        print(f"wrote {path}")
    if args.no_download:
        return 0
    try:
        model_dir = fetch(args.cache)
    except (ValueError, OSError, tarfile.TarError) as e:
        print(f"ERROR: {e}", file=sys.stderr)
        return 1
    print(f"model files:    {model_dir}")
    if args.llm:
        try:
            llm_dir = fetch_llm(args.cache)
        except (ValueError, OSError) as e:
            print(f"ERROR: {e}", file=sys.stderr)
            return 1
        print(f"llm files:      {llm_dir}")
    print(f"release assets: {args.cache / 'release'}")
    return 0


if __name__ == "__main__":  # pragma: no cover
    sys.exit(main())
