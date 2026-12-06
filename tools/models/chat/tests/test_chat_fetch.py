import hashlib
import io
import json
import tarfile
from pathlib import Path

import pytest

from tools.models.chat import fetch as cf

CONTENT = {"a.onnx": b"model bytes", "tokens.txt": b"<unk> 0\n"}
ROOT = Path(__file__).resolve().parents[4]


def pin(name: str, data: bytes) -> cf.Pin:
    return cf.Pin(name, hashlib.sha256(data).hexdigest(), len(data))


def make_archive(members: dict[str, bytes]) -> bytes:
    out = io.BytesIO()
    with tarfile.open(fileobj=out, mode="w:bz2") as tar:
        for name, data in members.items():
            info = tarfile.TarInfo(f"{cf.ARCHIVE_ROOT}/{name}")
            info.size = len(data)
            tar.addfile(info, io.BytesIO(data))
    return out.getvalue()


def downloader_of(data: bytes, calls: list[str]):
    def download(url: str, dest: Path) -> None:
        calls.append(url)
        dest.write_bytes(data)

    return download


FILES = tuple(pin(n, d) for n, d in CONTENT.items())


def test_fetch_unpacks_verifies_and_stages_the_release(tmp_path):
    packed = make_archive({**CONTENT, "extra.wav": b"not used"})
    calls: list[str] = []
    args = dict(
        downloader=downloader_of(packed, calls),
        archive=pin("model.tar.bz2", packed),
        files=FILES,
        url="https://upstream.test/model.tar.bz2",
    )
    model_dir = cf.fetch(tmp_path, **args)
    assert model_dir == tmp_path / cf.MODEL
    assert sorted(p.name for p in model_dir.iterdir()) == ["a.onnx", "tokens.txt"]
    release = tmp_path / "release"
    assert (release / f"{cf.MODEL}-a.onnx").read_bytes() == CONTENT["a.onnx"]
    sums = (release / "SHA256SUMS").read_text(encoding="utf-8")
    assert f"{FILES[0].sha256}  {cf.MODEL}-a.onnx\n" in sums
    # A second run uses the cache.
    cf.fetch(tmp_path, **args)
    assert calls == ["https://upstream.test/model.tar.bz2"]


def test_fetch_rejects_a_wrong_archive(tmp_path):
    packed = make_archive(CONTENT)
    with pytest.raises(ValueError, match="model.tar.bz2"):
        cf.fetch(
            tmp_path,
            downloader=downloader_of(packed + b"x", []),
            archive=pin("model.tar.bz2", packed),
            files=FILES,
        )
    assert not (tmp_path / "upstream" / "model.tar.bz2").exists()


@pytest.mark.parametrize(
    "members, message",
    [
        ({"a.onnx": b"model bytes"}, "not in the archive"),
        ({**CONTENT, "tokens.txt": b"changed"}, "pinned SHA-256"),
    ],
)
def test_fetch_rejects_a_missing_or_changed_file(tmp_path, members, message):
    packed = make_archive(members)
    with pytest.raises(ValueError, match=message):
        cf.fetch(
            tmp_path,
            downloader=downloader_of(packed, []),
            archive=pin("model.tar.bz2", packed),
            files=FILES,
        )


def test_the_committed_manifest_matches_the_pins():
    committed = json.loads((ROOT / cf.MANIFEST).read_text(encoding="utf-8"))
    assert committed == cf.build_manifest()
    assert committed["release"] == "chat-models-v1"
    kinds = {e["kind"]: e["model"] for e in committed["files"]}
    assert kinds == {"asr": cf.MODEL, "llm": cf.LLM_MODEL}
    for entry in committed["files"]:
        asset = cf.asset_name(entry["name"], entry["model"])
        assert entry["url"].endswith(f"/chat-models-v1/{asset}")
    llm = [e for e in committed["files"] if e["kind"] == "llm"]
    assert any(e["name"].endswith(".gguf") for e in llm)
    assert any(e["name"] == "LICENSE" for e in llm)


LLM_CONTENT = {"m.gguf": b"gguf bytes", "LICENSE": b"Apache"}
LLM_FILES = tuple(pin(n, d) for n, d in LLM_CONTENT.items())


def llm_downloader(content: dict[str, bytes], calls: list[str]):
    def download(url: str, dest: Path) -> None:
        calls.append(url)
        dest.write_bytes(content[url.rsplit("/", 1)[1]])

    return download


def test_fetch_llm_downloads_verifies_and_stages(tmp_path):
    calls: list[str] = []
    args = dict(files=LLM_FILES, base_url="https://hf.test/repo")
    folder = cf.fetch_llm(tmp_path, downloader=llm_downloader(LLM_CONTENT, calls), **args)
    assert folder == tmp_path / cf.LLM_MODEL
    release = tmp_path / "release"
    assert (release / f"{cf.LLM_MODEL}-m.gguf").read_bytes() == b"gguf bytes"
    assert calls == ["https://hf.test/repo/m.gguf", "https://hf.test/repo/LICENSE"]
    # A second run uses the cache and keeps one line per file.
    cf.fetch_llm(tmp_path, downloader=llm_downloader(LLM_CONTENT, calls), **args)
    assert len(calls) == 2
    sums = (release / "SHA256SUMS").read_text(encoding="utf-8").splitlines()
    assert len(sums) == 2


def test_fetch_llm_uses_a_file_placed_in_upstream_llm(tmp_path):
    placed = tmp_path / "upstream-llm"
    placed.mkdir()
    for name, data in LLM_CONTENT.items():
        (placed / name).write_bytes(data)
    calls: list[str] = []
    args = dict(files=LLM_FILES, base_url="https://hf.test/repo")
    folder = cf.fetch_llm(tmp_path, downloader=llm_downloader(LLM_CONTENT, calls), **args)
    assert calls == []
    assert (folder / "m.gguf").read_bytes() == b"gguf bytes"
    assert (tmp_path / "release" / f"{cf.LLM_MODEL}-m.gguf").exists()


def test_fetch_llm_ignores_a_wrong_placed_file(tmp_path):
    placed = tmp_path / "upstream-llm"
    placed.mkdir()
    (placed / "m.gguf").write_bytes(b"truncated")
    calls: list[str] = []
    args = dict(files=LLM_FILES, base_url="https://hf.test/repo")
    folder = cf.fetch_llm(tmp_path, downloader=llm_downloader(LLM_CONTENT, calls), **args)
    assert calls[0] == "https://hf.test/repo/m.gguf"
    assert (folder / "m.gguf").read_bytes() == b"gguf bytes"


def test_fetch_llm_rejects_a_wrong_file(tmp_path):
    bad = {**LLM_CONTENT, "m.gguf": b"tampered"}
    with pytest.raises(ValueError, match="m.gguf"):
        cf.fetch_llm(
            tmp_path,
            downloader=llm_downloader(bad, []),
            files=LLM_FILES,
            base_url="https://hf.test/repo",
        )
    assert not (tmp_path / cf.LLM_MODEL / "m.gguf").exists()


def test_the_speech_fetch_keeps_the_llm_checksums(tmp_path):
    cf.fetch_llm(
        tmp_path,
        downloader=llm_downloader(LLM_CONTENT, []),
        files=LLM_FILES,
        base_url="https://hf.test/repo",
    )
    packed = make_archive(CONTENT)
    cf.fetch(
        tmp_path,
        downloader=downloader_of(packed, []),
        archive=pin("model.tar.bz2", packed),
        files=FILES,
    )
    sums = (tmp_path / "release" / "SHA256SUMS").read_text(encoding="utf-8")
    assert f"{cf.LLM_MODEL}-m.gguf" in sums
    assert f"{cf.MODEL}-a.onnx" in sums


def test_main_fetches_the_llm_on_request(tmp_path, monkeypatch, capsys):
    monkeypatch.setattr(cf, "fetch", lambda cache: cache / cf.MODEL)
    monkeypatch.setattr(cf, "fetch_llm", lambda cache: cache / cf.LLM_MODEL)
    assert cf.main(["--cache", str(tmp_path), "--llm"]) == 0
    assert "llm files" in capsys.readouterr().out

    def fail(cache):
        raise ValueError("bad llm")

    monkeypatch.setattr(cf, "fetch_llm", fail)
    assert cf.main(["--cache", str(tmp_path), "--llm"]) == 1
    assert "bad llm" in capsys.readouterr().err


def test_default_cache(monkeypatch, tmp_path):
    monkeypatch.setenv("CHAT_MODEL_CACHE", str(tmp_path))
    assert cf.default_cache() == tmp_path
    monkeypatch.delenv("CHAT_MODEL_CACHE")
    assert cf.default_cache().parts[-2:] == ("speech-coach", "chat-models")


def test_main_writes_the_manifest(tmp_path, capsys):
    (tmp_path / "assets" / "models").mkdir(parents=True)
    assert cf.main(["--root", str(tmp_path), "--write-manifest", "--no-download"]) == 0
    assert (tmp_path / cf.MANIFEST).read_text(encoding="utf-8") == cf.manifest_text()


def test_main_reports_failure_and_success(tmp_path, monkeypatch, capsys):
    def fail(cache):
        raise ValueError("bad file")

    monkeypatch.setattr(cf, "fetch", fail)
    assert cf.main(["--cache", str(tmp_path)]) == 1
    assert "bad file" in capsys.readouterr().err
    monkeypatch.setattr(cf, "fetch", lambda cache: cache / cf.MODEL)
    assert cf.main(["--cache", str(tmp_path)]) == 0
    assert "release assets" in capsys.readouterr().out


def test_download_is_atomic(tmp_path):
    source = tmp_path / "source"
    source.write_bytes(b"abc")
    cf.download(source.as_uri(), tmp_path / "copy")
    assert (tmp_path / "copy").read_bytes() == b"abc"
    assert not (tmp_path / "copy.part").exists()
