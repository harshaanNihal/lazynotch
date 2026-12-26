#!/usr/bin/env python3
"""Checks the assembled site before it is published: every local link, image and #anchor must exist, so must every
address in scripts/site-addresses.txt, and no page may carry a home folder path or an email address.
Usage: scripts/build-site.sh && scripts/check-site.py [site folder, default build/site]"""
import pathlib, re, sys
from html.parser import HTMLParser
from urllib.parse import unquote, urlsplit

root = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "build/site").resolve()


class Page(HTMLParser):
    def __init__(self, text):
        super().__init__()
        self.ids, self.links = set(), []
        self.feed(text)

    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        if attrs.get("id"):
            self.ids.add(attrs["id"])
        self.links += [attrs[k] for k in ("href", "src") if attrs.get(k)]


texts = {p: p.read_text(encoding="utf-8") for p in root.rglob("*.html")}
pages = {p: Page(t) for p, t in texts.items()}
problems = []
for path, page in pages.items():
    name = path.relative_to(root)
    for link in page.links:
        url = urlsplit(link)
        if url.scheme or url.netloc:
            continue
        # GitHub Pages serves the folder at /lazynotch/.
        if url.path.startswith("/lazynotch/"):
            target = (root / unquote(url.path.removeprefix("/lazynotch/"))).resolve()
        else:
            target = (path.parent / unquote(url.path)).resolve() if url.path else path
        if target.is_dir():
            target /= "index.html"
        outside = url.path.startswith("/") and not url.path.startswith("/lazynotch/")
        if outside or (target != root / "index.html" and root not in target.parents):
            problems.append(f"{name}: {link} leaves the site folder")
        elif not target.is_file():
            problems.append(f"{name}: {link} does not exist")
        elif url.fragment and target in pages and url.fragment not in pages[target].ids:
            problems.append(f"{name}: {link} has no such anchor")
    for leak in re.findall(r"/Users/\w+|[\w.+-]+@[\w-]+\.(?!png|jpg|svg|webp)\w{2,}", texts[path]):
        if leak not in ("/Users/you", "/Users/name", "/Users/sample"):
            problems.append(f"{name}: personal detail {leak!r}")

addresses = pathlib.Path(__file__).with_name("site-addresses.txt").read_text(encoding="utf-8")
for line in addresses.splitlines():
    if line and not line.startswith("#"):
        name, _, anchor = line.partition("#")
        page = pages.get(root / name)
        if not page or (anchor and anchor not in page.ids):
            problems.append(f"old address {line} is gone")

print("\n".join(problems) or f"{len(pages)} pages, all links and anchors resolve")
sys.exit(bool(problems) or not pages)
