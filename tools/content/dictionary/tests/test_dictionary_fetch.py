import hashlib
import io

import pytest

from tools.content.dictionary import fetch

DATA = b"wordnet bytes"
SHA = hashlib.sha256(DATA).hexdigest()


@pytest.fixture
def opened(monkeypatch):
    calls = []

    def urlopen(url, timeout):
        calls.append(url)
        return io.BytesIO(DATA)

    monkeypatch.setattr(fetch.urllib.request, "urlopen", urlopen)
    return calls


def test_downloads_once_and_verifies(tmp_path, opened):
    dest = tmp_path / "data" / "wn.xml.gz"
    assert fetch.fetch(dest, SHA) == dest
    assert fetch.fetch(dest, SHA) == dest
    assert dest.read_bytes() == DATA
    assert opened == [fetch.SOURCE_URL]


def test_hash_mismatch_raises_and_removes_the_file(tmp_path, opened):
    dest = tmp_path / "wn.xml.gz"
    with pytest.raises(fetch.FetchError, match="expected"):
        fetch.fetch(dest, "0" * 64)
    assert not dest.exists()


def test_print_hash(tmp_path, opened, capsys):
    dest = tmp_path / "wn.xml.gz"
    assert fetch.main(["--dest", str(dest), "--print-hash"]) == 0
    assert capsys.readouterr().out.strip() == SHA


def test_main_checks_the_pinned_hash(tmp_path, opened, capsys):
    assert fetch.main(["--dest", str(tmp_path / "wn.xml.gz")]) == 1
    assert "SHA-256" in capsys.readouterr().err


def test_main_prints_the_path(tmp_path, monkeypatch, capsys):
    monkeypatch.setattr(fetch, "fetch", lambda dest: dest)
    assert fetch.main(["--dest", str(tmp_path / "a.gz")]) == 0
    assert "a.gz" in capsys.readouterr().out
