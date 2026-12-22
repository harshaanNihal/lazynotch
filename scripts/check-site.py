#!/usr/bin/env python3
"""Checks the static site before it is published: every local link, image and #anchor must exist, and no page may
carry a home folder path or an email address. Usage: scripts/check-site.py [site folder, default site]"""
import pathlib, re, sys
from html.parser import HTMLParser
from urllib.parse import unquote, urlsplit

root = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "site").resolve()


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


# Files starting with "_" are templates and are not published.
texts = {p: p.read_text(encoding="utf-8") for p in root.rglob("*.html") if not p.name.startswith("_")}
pages = {p: Page(t) for p, t in texts.items()}
problems = []
for path, page in pages.items():
    name = path.relative_to(root)
    for link in page.links:
        url = urlsplit(link)
        if url.scheme or url.netloc:
            continue
        target = (path.parent / unquote(url.path)).resolve() if url.path else path
        if target.is_dir():
            target /= "index.html"
        if link.startswith("/") or root not in target.parents:
            problems.append(f"{name}: {link} leaves the site folder")
        elif not target.is_file() or target.name.startswith("_"):
            problems.append(f"{name}: {link} does not exist")
        elif url.fragment and target in pages and url.fragment not in pages[target].ids:
            problems.append(f"{name}: {link} has no such anchor")
    for leak in re.findall(r"/Users/\w+|[\w.+-]+@[\w-]+\.(?!png|jpg|svg|webp)\w{2,}", texts[path]):
        if leak not in ("/Users/you", "/Users/name", "/Users/sample"):
            problems.append(f"{name}: personal detail {leak!r}")

print("\n".join(problems) or f"{len(pages)} pages, all links and anchors resolve")
sys.exit(bool(problems) or not pages)
