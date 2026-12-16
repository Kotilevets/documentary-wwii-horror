"""Exercise the standalone selector in offline Chrome with disposable MP3 tones."""
import configparser
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import zipfile

from playwright.sync_api import expect, sync_playwright

ROOT = Path(__file__).resolve().parents[1]
source = configparser.ConfigParser(interpolation=None)
source.read(ROOT / "music/preview.cfg", encoding="utf-8")
main = {k: json.loads(v) for k, v in source["tracks"].items()}
alt = {k: v[:-4] + ("1" if k == "dream" else " 1") + ".mp3" for k, v in main.items()}


def read_config(data):
    parser = configparser.ConfigParser(interpolation=None)
    parser.read_string(data.decode("utf-8"))
    return {k: json.loads(v) for k, v in parser["tracks"].items()}


with tempfile.TemporaryDirectory() as tmp, sync_playwright() as pw:
    files = [Path(tmp) / s for s in [*main.values(), *alt.values()]]
    for i, path in enumerate(files):
        subprocess.run(["ffmpeg", "-v", "error", "-f", "lavfi", "-i",
                        f"sine=frequency={330 + 30*i}:duration=2", "-codec:a",
                        "libmp3lame", str(path)], check=True)
    browser = pw.chromium.launch(executable_path=shutil.which("google-chrome"))
    ctx = browser.new_context(offline=True, service_workers="block", accept_downloads=True)
    errors = []
    ctx.on("request", lambda r: errors.append(r.url) if r.url.startswith(("http:", "https:")) else None)
    page = ctx.new_page()
    page.on("pageerror", lambda e: errors.append(str(e)))
    page.on("websocket", lambda ws: errors.append(ws.url))
    page.goto((ROOT / "docs/music.html").as_uri())
    pick, save = page.locator("#files"), page.locator("#save")
    expect(save).to_be_disabled()
    pick.set_input_files(files[:2])
    expect(page.locator("#status")).to_contain_text("2 из 3")
    pick.set_input_files({"name": main["dugout"], "mimeType": "audio/mpeg", "buffer": b"not an MP3"})
    expect(page.locator("#status")).to_contain_text("Пропущены")
    expect(save).to_be_disabled()
    pick.set_input_files(files[::-1])
    expect(save).to_be_enabled(timeout=15000)
    for mode, names in [("main", main), ("alt", alt)]:
        for cue in names:
            radio = page.locator(f'input[name={cue}][value={mode}]')
            if mode == "alt":
                radio.check()
            expect(radio).to_be_checked()
        page.wait_for_function("""() => [...document.querySelectorAll('audio')].length === 3 &&
            [...document.querySelectorAll('audio')].every(a => a.readyState >= 1 && a.duration > 0)""")
        with page.expect_download() as grab:
            save.click()
        item = grab.value
        assert item.suggested_filename == "music.zip"
        with zipfile.ZipFile(item.path()) as z:
            assert sorted(z.namelist()) == sorted(["music/preview.cfg", *("music/" + s for s in names.values())])
            assert read_config(z.read("music/preview.cfg")) == names
            for name in names.values():
                data = z.read("music/" + name)
                assert data == (Path(tmp) / name).read_bytes()
        print("PASS offline selection, decoding, configuration and byte identity", mode)
    page.set_viewport_size({"width": 360, "height": 780})
    assert page.evaluate("document.documentElement.scrollWidth <= window.innerWidth")
    browser.close()
    assert not errors, errors
    print("PASS no network, broken take rejected, small screen layout")
