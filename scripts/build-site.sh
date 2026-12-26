#!/bin/sh
# Builds the docs and puts the published site together in build/site: site/ plus the docs under docs/.
set -eu
cd "$(dirname "$0")/.."
export ASTRO_TELEMETRY_DISABLED=1

(
  cd docs-site
  [ -d node_modules ] || npm ci
  npm run build
)

rm -rf build/site
mkdir -p build/site
cp -R site/. build/site/
cp -R docs-site/dist build/site/docs

# These two were index.html pages before; README.md and old links still use those addresses.
for section in extensions develop; do
  cp "build/site/docs/$section.html" "build/site/docs/$section/index.html"
done
