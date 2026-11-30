#!/usr/bin/env bash
# Deploy the current portfolio from local GitHub working copies to AdminVPS.
# Domain/DNS/TLS/Caddy configuration is intentionally left untouched.
set -Eeuo pipefail
umask 022

SITE_DIR="/opt/src/alekspo-site-"
MEDIA_DIR="/opt/src/alekspo-preview"
DEST="/srv/www/alekspo"
BACKUP_DIR="/srv/www/.alekspo-backups"

if [[ "${EUID}" -ne 0 ]]; then
  echo "ERROR: run this deployment with sudo bash." >&2
  exit 1
fi

SITE_FILES=(
  index.html styles.css refinements.css design-system.css site-update.css
  script.js site-update.js resume-assets.js favicon.svg
  resume_full.pdf resume_short.pdf resume_portrait.webp
)
MEDIA_FILES=(alekspo_industry_story.mp4 alekspo_industry_poster.jpg alekspo_portrait_2026.webp)

for asset in "${SITE_FILES[@]}"; do
  [[ -s "$SITE_DIR/$asset" ]] || { echo "ERROR: missing or empty $SITE_DIR/$asset" >&2; exit 1; }
done
for asset in "${MEDIA_FILES[@]}"; do
  [[ -s "$MEDIA_DIR/$asset" ]] || { echo "ERROR: missing or empty $MEDIA_DIR/$asset" >&2; exit 1; }
done
for pdf in resume_full.pdf resume_short.pdf; do
  [[ "$(head -c 4 "$SITE_DIR/$pdf")" == "%PDF" ]] || {
    echo "ERROR: $pdf is not a PDF file" >&2; exit 1;
  }
done

install -d -m 0755 "$DEST" "$BACKUP_DIR"
STAGE="$(mktemp -d /srv/www/.alekspo-stage.XXXXXXXX)"
trap 'rm -rf "$STAGE"' EXIT

# Retain current file organization. Avoid publishing Git internals and deployment scripts.
rsync -a --exclude='/.git/' --exclude='/.github/' --exclude='/CNAME' --exclude='/deploy-vps.sh' "$SITE_DIR/" "$STAGE/"
for asset in "${MEDIA_FILES[@]}"; do
  install -m 0644 "$MEDIA_DIR/$asset" "$STAGE/$asset"
done

python3 - "$STAGE" <<'PY'
from pathlib import Path
import sys
root = Path(sys.argv[1])
html = (root / "index.html").read_text(encoding="utf-8")
base = "https://alekspforii-creator.github.io/alekspo-preview/"
for name in ("alekspo_industry_story.mp4", "alekspo_industry_poster.jpg",
             "alekspo_portrait_2026.webp"):
    html = html.replace(base + name, name)
# The hero portrait and downloadable PDFs must be hosted locally.
for name in ("resume_portrait.webp", "resume_full.pdf", "resume_short.pdf",
             "alekspo_industry_story.mp4", "alekspo_industry_poster.jpg"):
    if not (root / name).is_file():
        raise SystemExit(f"ERROR: missing deployed asset {name}")
if 'src="resume_portrait.webp"' not in html:
    raise SystemExit("ERROR: HTML has no resume portrait source")
if 'resume-assets.js' not in html:
    raise SystemExit("ERROR: missing resume button script tag")
(root / "index.html").write_text(html, encoding="utf-8")
# CSS for background video can be carried from preview independently.
for css_name in ("site-update.css",):
    path = root / css_name
    css = path.read_text(encoding="utf-8").replace(base, "")
    path.write_text(css, encoding="utf-8")
PY

# Reversible backup before modifying the currently served directory.
STAMP="$(date -u +%Y%m%dT%H%M%SZ)"
if [[ -f "$DEST/index.html" ]]; then
  tar -C /srv/www -czf "$BACKUP_DIR/alekspo-$STAMP.tar.gz" alekspo
  echo "Backup: $BACKUP_DIR/alekspo-$STAMP.tar.gz"
fi

# Non-destructive sync: preserve unrelated server content.
rsync -a --delay-updates "$STAGE/" "$DEST/"

echo "SUCCESS: current portfolio deployed to $DEST"
for asset in index.html resume_full.pdf resume_short.pdf resume_portrait.webp alekspo_industry_story.mp4 alekspo_industry_poster.jpg; do
  ls -lh "$DEST/$asset"
done
echo "Check https://alekspo.ru/ and both PDF download links in a browser."
