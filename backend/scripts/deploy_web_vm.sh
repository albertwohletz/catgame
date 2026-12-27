#!/usr/bin/env bash
# Export the Godot Web release build and deploy it to https://catgame.al/ on the GCP VM.
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
GODOT_BIN="${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}"
GCLOUD_BIN="${GCLOUD_BIN:-$HOME/google-cloud-sdk/bin/gcloud}"
GCP_PROJECT="${GCP_PROJECT:-shubert}"
GCP_ZONE="${GCP_ZONE:-us-central1-c}"
GCP_VM="${GCP_VM:-instance-20250603-050045}"

if [[ ! -x "$GODOT_BIN" ]]; then
  GODOT_BIN="$(command -v godot)"
fi
if [[ ! -x "$GCLOUD_BIN" ]]; then
  GCLOUD_BIN="$(command -v gcloud)"
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo "1/3 Exporting Godot Web release build..."
mkdir -p "$TMP_DIR/web"
"$GODOT_BIN" --headless --path "$PROJECT_DIR" --export-release "Web" "$TMP_DIR/web/index.html"
cp "$PROJECT_DIR"/web/manifest.webmanifest "$PROJECT_DIR"/web/*.png "$TMP_DIR/web/"

echo "2/3 Compressing Web build..."
COPYFILE_DISABLE=1 tar -czf "$TMP_DIR/catgame_web.tar.gz" -C "$TMP_DIR/web" .

echo "3/3 Uploading to $GCP_VM ($GCP_PROJECT/$GCP_ZONE)..."
CLOUDSDK_PYTHON="${CLOUDSDK_PYTHON:-/Library/GoogleCorpSupport/Python/3.11/bin/python3.11}" \
CLOUDSDK_CONTEXT_AWARE_USE_CLIENT_CERTIFICATE=false \
"$GCLOUD_BIN" compute scp "$TMP_DIR/catgame_web.tar.gz" "${GCP_VM}:~/catgame_web.tar.gz" \
  --project="$GCP_PROJECT" --zone="$GCP_ZONE" --quiet

CLOUDSDK_PYTHON="${CLOUDSDK_PYTHON:-/Library/GoogleCorpSupport/Python/3.11/bin/python3.11}" \
CLOUDSDK_CONTEXT_AWARE_USE_CLIENT_CERTIFICATE=false \
"$GCLOUD_BIN" compute ssh "$GCP_VM" \
  --project="$GCP_PROJECT" --zone="$GCP_ZONE" --quiet \
  --command="mkdir -p ~/catgame-backend/www_new && tar -xzf ~/catgame_web.tar.gz -C ~/catgame-backend/www_new && rm -rf ~/catgame-backend/www_old && (mv ~/catgame-backend/www ~/catgame-backend/www_old 2>/dev/null || true) && mv ~/catgame-backend/www_new ~/catgame-backend/www && rm -rf ~/catgame-backend/www_old ~/catgame_web.tar.gz && ls -lh ~/catgame-backend/www"

echo "Done! CatGame is live at https://catgame.al/"
