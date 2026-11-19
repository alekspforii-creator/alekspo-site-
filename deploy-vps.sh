#!/usr/bin/env bash
# Assemble portfolio and self-hosted media for the AdminVPS.
set -euo pipefail

SITE_DIR="/opt/src/alekspo-site-"
MEDIA_DIR="/opt/src/alekspo-preview"
DEST="/srv/www/alekspo"

for asset in alekspo_portrait_2026.webp alekspo_industry_story.mp4 alekspo_industry_poster.jpg; do
  if [[ ! -s "$MEDIA_DIR/$asset" ]]; then
    echo "ERROR: missing or empty media file $MEDIA_DIR/$asset" >&2
    exit 1
  fi
done
if [[ ! -s "$SITE_DIR/index.html" ]]; then
  echo "ERROR: missing portfolio index.html in $SITE_DIR" >&2
  exit 1
fi

install -d -m 0755 "$DEST"
rsync -a --exclude='/.git/' --exclude='CNAME' --exclude='deploy-vps.sh' "$SITE_DIR/" "$DEST/"
for asset in alekspo_portrait_2026.webp alekspo_industry_story.mp4 alekspo_industry_poster.jpg; do
  install -m 0644 "$MEDIA_DIR/$asset" "$DEST/$asset"
done

python3 - "$DEST/index.html" <<'PY'
from pathlib import Path
import sys

page = Path(sys.argv[1])
html = page.read_text(encoding="utf-8")
base = "https://alekspforii-creator.github.io/alekspo-preview/"
assets = (
    "alekspo_portrait_2026.webp",
    "alekspo_industry_story.mp4",
    "alekspo_industry_poster.jpg",
)
for name in assets:
    old = base + name
    if old not in html and f'"{name}"' not in html:
        raise SystemExit(f"ERROR: expected source for {name} was not found")
    html = html.replace(old, name)
page.write_text(html, encoding="utf-8")
PY

echo "SUCCESS: portfolio and local media prepared in $DEST"
ls -lh "$DEST/index.html" "$DEST/alekspo_portrait_2026.webp" \
  "$DEST/alekspo_industry_poster.jpg" "$DEST/alekspo_industry_story.mp4"
