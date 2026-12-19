"""Build a self-contained Flutter web release with an offline application shell."""

import argparse
import hashlib
import json
import os
import pathlib
import shutil
import subprocess


ROOT = pathlib.Path(__file__).resolve().parents[1]
BUILD = ROOT / "build" / "web"


def build(base_href="/"):
    flutter = os.environ.get("FLUTTER") or shutil.which("flutter")
    if flutter is None:
        raise SystemExit("Install Flutter and add its bin directory to PATH or set FLUTTER.")
    subprocess.run(
        [
            flutter, "build", "web", "--no-web-resources-cdn", "--no-wasm-dry-run",
            "--base-href", base_href,
        ],
        cwd=ROOT,
        check=True,
    )
    if not (BUILD / "sqlite3.wasm").is_file() or not (BUILD / "sqflite_sw.js").is_file():
        raise SystemExit("Generate the SQLite web assets before building.")

    index = BUILD / "index.html"
    index.write_text(
        index.read_text(encoding="utf-8").replace(
            "</body>",
            '<script>if ("serviceWorker" in navigator) '
            'navigator.serviceWorker.register("offline-worker.js")'
            '.catch(console.error);</script>\n</body>',
        ),
        encoding="utf-8",
    )

    files = sorted(
        file for file in BUILD.rglob("*")
        if file.is_file() and file.name != "offline-worker.js"
        and file.suffix not in {".map", ".deps"}
        and not any(part.startswith(".") for part in file.relative_to(BUILD).parts)
    )
    digest = hashlib.sha256()
    urls = []
    for file in files:
        name = file.relative_to(BUILD).as_posix()
        urls.append(name)
        digest.update(name.encode())
        digest.update(file.read_bytes())

    cache_version = "addiction-tracker-" + digest.hexdigest()[:16]
    script = (
        f"const CACHE = {json.dumps(cache_version)};\n"
        f"const ASSETS = {json.dumps(urls)};\n"
        + """
self.addEventListener("install", event => {
  event.waitUntil(caches.open(CACHE).then(cache => cache.addAll(ASSETS)));
});
self.addEventListener("activate", event => {
  event.waitUntil(caches.keys().then(keys => Promise.all(keys
    .filter(key => key.startsWith("addiction-tracker-") && key !== CACHE)
    .map(key => caches.delete(key)))));
});
self.addEventListener("fetch", event => {
  const request = event.request;
  if (request.method !== "GET" || new URL(request.url).origin !== self.location.origin) return;
  event.respondWith(caches.open(CACHE).then(async cache => {
    if (request.mode === "navigate") {
      return (await cache.match("index.html")) || fetch(request);
    }
    return (await cache.match(request)) || fetch(request);
  }));
});
"""
    )
    (BUILD / "offline-worker.js").write_text(script, encoding="utf-8")
    print(f"Web release ready at {BUILD} ({len(urls)} offline assets)")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--base-href", default="/", help="URL path, including leading and trailing slashes")
    args = parser.parse_args()
    build(args.base_href)
