#!/usr/bin/env bash
# Export the Godot Web release build and deploy it to https://catgame.al/ on the GCP VM.
#
# Modes:
#   ./backend/scripts/deploy_web_vm.sh                 Local Godot export -> upload -> safe in-place swap
#   ./backend/scripts/deploy_web_vm.sh --cloud [ref]   Zero-upload cloud build directly on the VM (default ref: main)
#   ./backend/scripts/deploy_web_vm.sh --help          Show full usage and environment overrides
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
GODOT_BIN="${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}"
GCLOUD_BIN="${GCLOUD_BIN:-$HOME/google-cloud-sdk/bin/gcloud}"
GCP_PROJECT="${GCP_PROJECT:-shubert}"
GCP_ZONE="${GCP_ZONE:-us-central1-c}"
GCP_VM="${GCP_VM:-instance-20250603-050045}"
CLOUDSDK_PYTHON="${CLOUDSDK_PYTHON:-/Library/GoogleCorpSupport/Python/3.11/bin/python3.11}"

SSH_KEY="${SSH_KEY:-$HOME/.ssh/google_compute_engine}"
SSH_USER="${SSH_USER:-wohletz}"
SSH_HOST="${SSH_HOST:-catgame.al}"
SSH_TARGET="${SSH_TARGET:-}"
USE_GCLOUD="${USE_GCLOUD:-0}"

REPO_URL="${REPO_URL:-https://github.com/albertwohletz/catgame.git}"
GODOT_VERSION="${GODOT_VERSION:-4.4.1}"
SITE_URL="${SITE_URL:-https://catgame.al}"

MODE="local"
GIT_REF="main"
TMP_DIR=""

cleanup_tmp() {
  if [[ -n "${TMP_DIR:-}" && -d "$TMP_DIR" ]]; then
    rm -rf "$TMP_DIR"
  fi
}
trap cleanup_tmp EXIT

usage() {
  cat <<'EOF'
Usage:
  deploy_web_vm.sh [OPTIONS]

Modes:
  (default)             Export Godot Web build locally, upload tarball to VM,
                        sync into ~/catgame-backend/www in-place (preserving
                        Caddy's Docker bind-mount inode), self-heal Caddy if
                        needed, and verify HTTPS 200.
  --cloud [git_ref]     Build and deploy 100% on the VM (zero local uploads).
                        Shallow-fetches git_ref (branch, tag, or commit;
                        default: main) from GitHub, caches Godot 4.4.1-stable
                        Linux + Web-only templates on the VM, exports Web,
                        updates ~/catgame-backend/www in-place, and verifies
                        HTTPS 200 + deployed VERSION.
  -h, --help            Show this help message and exit.

Environment overrides:
  SSH_TARGET            Direct SSH target (e.g. wohletz@catgame.al) using SSH_KEY
  SSH_KEY               SSH private key (default: ~/.ssh/google_compute_engine)
  USE_GCLOUD=1          Force gcloud compute ssh/scp instead of direct SSH
  GCP_PROJECT           GCP project ID (default: shubert)
  GCP_ZONE              GCP zone (default: us-central1-c)
  GCP_VM                GCP VM name (default: instance-20250603-050045)
  GODOT_BIN             Local Godot binary (default: /Applications/Godot.app/Contents/MacOS/Godot)
  GODOT_VERSION         Godot version for --cloud builds (default: 4.4.1)
  REPO_URL              Git repo URL for --cloud builds (default: https://github.com/albertwohletz/catgame.git)
  SITE_URL              Public site URL to verify (default: https://catgame.al)
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --cloud)
      MODE="cloud"
      if [[ $# -ge 2 && "$2" != -* ]]; then
        GIT_REF="$2"
        shift 2
      else
        shift
      fi
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Error: unknown argument '$1'" >&2
      echo "Run '$0 --help' for usage." >&2
      exit 1
      ;;
  esac
done

if [[ ! "$GIT_REF" =~ ^[A-Za-z0-9._/-]+$ ]]; then
  echo "Error: invalid git ref '$GIT_REF'" >&2
  exit 1
fi

resolve_gcloud_bin() {
  if [[ -x "$GCLOUD_BIN" ]]; then
    printf '%s\n' "$GCLOUD_BIN"
  elif command -v gcloud >/dev/null 2>&1; then
    command -v gcloud
  else
    return 1
  fi
}

direct_ssh_target() {
  if [[ -n "$SSH_TARGET" ]]; then
    printf '%s\n' "$SSH_TARGET"
  else
    printf '%s@%s\n' "$SSH_USER" "$SSH_HOST"
  fi
}

can_use_direct_ssh() {
  [[ -f "$SSH_KEY" ]] && command -v ssh >/dev/null 2>&1
}

run_ssh_direct() {
  local remote_cmd="$1"
  local target
  target="$(direct_ssh_target)"
  ssh -o BatchMode=yes -o ConnectTimeout=20 -i "$SSH_KEY" "$target" "$remote_cmd"
}

run_ssh_gcloud() {
  local remote_cmd="$1"
  local gbin
  gbin="$(resolve_gcloud_bin)"
  CLOUDSDK_PYTHON="$CLOUDSDK_PYTHON" \
  CLOUDSDK_CONTEXT_AWARE_USE_CLIENT_CERTIFICATE=false \
  "$gbin" compute ssh "$GCP_VM" \
    --project="$GCP_PROJECT" --zone="$GCP_ZONE" --quiet \
    --command="$remote_cmd"
}

run_scp_direct() {
  local src_file="$1"
  local remote_dest="$2"
  local target
  target="$(direct_ssh_target)"
  scp -o BatchMode=yes -o ConnectTimeout=20 -i "$SSH_KEY" "$src_file" "${target}:${remote_dest}"
}

run_scp_gcloud() {
  local src_file="$1"
  local remote_dest="$2"
  local gbin
  gbin="$(resolve_gcloud_bin)"
  CLOUDSDK_PYTHON="$CLOUDSDK_PYTHON" \
  CLOUDSDK_CONTEXT_AWARE_USE_CLIENT_CERTIFICATE=false \
  "$gbin" compute scp "$src_file" "${GCP_VM}:${remote_dest}" \
    --project="$GCP_PROJECT" --zone="$GCP_ZONE" --quiet
}

# Execute a remote command on the VM.
# - If SSH_TARGET is explicitly set, always use direct SSH.
# - In --cloud mode (unless USE_GCLOUD=1), prefer fast direct SSH via SSH_KEY, else gcloud.
# - In local mode, prefer gcloud (backwards-compatible) with automatic direct-SSH fallback.
run_remote() {
  local remote_cmd="$1"
  if [[ -n "$SSH_TARGET" ]]; then
    run_ssh_direct "$remote_cmd"
  elif [[ "$MODE" == "cloud" && "$USE_GCLOUD" != "1" ]] && can_use_direct_ssh; then
    run_ssh_direct "$remote_cmd"
  elif [[ "$USE_GCLOUD" == "1" ]]; then
    run_ssh_gcloud "$remote_cmd"
  elif resolve_gcloud_bin >/dev/null 2>&1; then
    if ! run_ssh_gcloud "$remote_cmd"; then
      if can_use_direct_ssh; then
        echo "gcloud ssh failed; falling back to direct SSH ($(direct_ssh_target))..." >&2
        run_ssh_direct "$remote_cmd"
      else
        return 1
      fi
    fi
  elif can_use_direct_ssh; then
    run_ssh_direct "$remote_cmd"
  else
    echo "Error: neither gcloud nor SSH key ($SSH_KEY) is available." >&2
    return 1
  fi
}

upload_file() {
  local src_file="$1"
  local remote_dest="$2"
  if [[ -n "$SSH_TARGET" ]]; then
    run_scp_direct "$src_file" "$remote_dest"
  elif [[ "$USE_GCLOUD" == "1" ]]; then
    run_scp_gcloud "$src_file" "$remote_dest"
  elif resolve_gcloud_bin >/dev/null 2>&1; then
    if ! run_scp_gcloud "$src_file" "$remote_dest"; then
      if can_use_direct_ssh; then
        echo "gcloud scp failed; falling back to direct scp ($(direct_ssh_target))..." >&2
        run_scp_direct "$src_file" "$remote_dest"
      else
        return 1
      fi
    fi
  elif can_use_direct_ssh; then
    run_scp_direct "$src_file" "$remote_dest"
  else
    echo "Error: neither gcloud nor SSH key ($SSH_KEY) is available." >&2
    return 1
  fi
}

# Shared remote snippet: verifies staged ~/catgame-backend/www_new, updates ~/catgame-backend/www
# in-place (preserving the host directory inode bound into Caddy's /srv/www mount), cleans stale
# files, and self-heals Caddy if /srv/www ever appears empty/stale inside the container.
build_remote_install_snippet() {
  local expected_version="${1:-}"
  cat <<EOF
set -euo pipefail
BACKEND_DIR="\$HOME/catgame-backend"
STAGE_DIR="\$BACKEND_DIR/www_new"
LIVE_DIR="\$BACKEND_DIR/www"

for req in index.html index.pck index.wasm manifest.webmanifest; do
  if [[ ! -s "\$STAGE_DIR/\$req" ]]; then
    echo "Error: staged build missing or empty file: \$STAGE_DIR/\$req" >&2
    exit 1
  fi
done

if [[ -n "$expected_version" ]]; then
  if ! grep -aqF "$expected_version" "\$STAGE_DIR/index.pck"; then
    echo "Error: expected version '$expected_version' not found in staged index.pck" >&2
    exit 1
  fi
fi

# Preserve LIVE_DIR inode so Caddy's ./www:/srv/www:ro bind mount never goes stale.
mkdir -p "\$LIVE_DIR"
python3 - "\$STAGE_DIR" "\$LIVE_DIR" <<'PY'
import os, shutil, sys
from pathlib import Path

stage = Path(sys.argv[1])
live = Path(sys.argv[2])
staged_names = sorted(p.name for p in stage.iterdir())
if not staged_names:
    raise SystemExit("Staged directory is empty")

# Replace assets first and index.html last via same-filesystem atomic rename.
ordered = [n for n in staged_names if n != "index.html"]
if "index.html" in staged_names:
    ordered.append("index.html")

for name in ordered:
    src = stage / name
    dst = live / name
    if dst.is_dir() and not dst.is_symlink():
        shutil.rmtree(dst)
    os.replace(src, dst)

# Remove obsolete files left behind from prior builds without replacing live dir inode.
keep = set(staged_names)
for existing in list(live.iterdir()):
    if existing.name not in keep:
        if existing.is_dir() and not existing.is_symlink():
            shutil.rmtree(existing)
        else:
            existing.unlink()
PY

rm -rf "\$STAGE_DIR"

# Post-deploy self-heal: verify Caddy container sees non-empty /srv/www/index.pck and index.html.
cd "\$BACKEND_DIR"
if ! docker compose exec -T caddy sh -c 'test -s /srv/www/index.pck && test -s /srv/www/index.html'; then
  echo "Detected stale Caddy /srv/www mount; recreating caddy container..."
  docker compose up -d --force-recreate --no-deps caddy
  sleep 2
  docker compose exec -T caddy sh -c 'test -s /srv/www/index.pck && test -s /srv/www/index.html'
fi

LIVE_VER="\$(grep -aoEm 1 '[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+' "\$LIVE_DIR/index.pck" || true)"
echo "Deployed live files (index.pck version: \${LIVE_VER:-unknown}):"
ls -lh "\$LIVE_DIR"
EOF
}

verify_public_site() {
  local base_url="${SITE_URL%/}"
  echo "Verifying live HTTPS endpoints at ${base_url}..."
  local root_code pck_code
  root_code="$(curl -sS -o /dev/null -w '%{http_code}' -I "${base_url}/")"
  pck_code="$(curl -sS -o /dev/null -w '%{http_code}' -I "${base_url}/index.pck")"
  echo "  GET ${base_url}/          -> HTTP ${root_code}"
  echo "  GET ${base_url}/index.pck -> HTTP ${pck_code}"
  if [[ "$root_code" != "200" || "$pck_code" != "200" ]]; then
    echo "Error: live site verification failed (expected HTTP 200 for / and /index.pck)." >&2
    exit 1
  fi
}

deploy_local() {
  if [[ ! -x "$GODOT_BIN" ]]; then
    GODOT_BIN="$(command -v godot)"
  fi

  local local_ver=""
  if [[ -f "$PROJECT_DIR/VERSION" ]]; then
    local_ver="$(tr -d '[:space:]' < "$PROJECT_DIR/VERSION")"
  fi

  TMP_DIR="$(mktemp -d)"

  echo "1/4 Exporting Godot Web release build locally (${local_ver:-unknown})..."
  mkdir -p "$TMP_DIR/web"
  "$GODOT_BIN" --headless --path "$PROJECT_DIR" --export-release "Web" "$TMP_DIR/web/index.html"
  cp "$PROJECT_DIR"/web/manifest.webmanifest "$PROJECT_DIR"/web/*.png "$TMP_DIR/web/"

  echo "2/4 Compressing Web build..."
  COPYFILE_DISABLE=1 tar -czf "$TMP_DIR/catgame_web.tar.gz" -C "$TMP_DIR/web" .

  echo "3/4 Uploading tarball to VM and updating ~/catgame-backend/www in-place..."
  upload_file "$TMP_DIR/catgame_web.tar.gz" "~/catgame_web.tar.gz"

  local install_snippet remote_cmd
  install_snippet="$(build_remote_install_snippet "$local_ver")"
  remote_cmd="$(cat <<EOF
set -euo pipefail
rm -rf "\$HOME/catgame-backend/www_new"
mkdir -p "\$HOME/catgame-backend/www_new"
tar -xzf "\$HOME/catgame_web.tar.gz" -C "\$HOME/catgame-backend/www_new"
rm -f "\$HOME/catgame_web.tar.gz"
$install_snippet
EOF
)"
  run_remote "$remote_cmd"

  echo "4/4 Running public HTTPS check..."
  verify_public_site
  echo "Done! CatGame ${local_ver} is live at ${SITE_URL%/}/"
}

deploy_cloud() {
  local godot_release="${GODOT_VERSION}-stable"
  local godot_tpl_dir="${GODOT_VERSION}.stable"
  local install_snippet remote_cmd

  echo "Deploying CatGame 100% cloud-to-cloud on VM (ref: ${GIT_REF}, Godot ${godot_release}, zero local uploads)..."
  install_snippet="$(build_remote_install_snippet "")"

  remote_cmd="$(cat <<EOF
set -euo pipefail

REPO_URL="$REPO_URL"
GIT_REF="$GIT_REF"
GODOT_RELEASE="$godot_release"
GODOT_TEMPLATE_DIR="$godot_tpl_dir"
SRC_DIR="\$HOME/catgame_web_src"
GODOT_BIN="\$HOME/.local/bin/godot"
TPL_DIR="\$HOME/.local/share/godot/export_templates/\$GODOT_TEMPLATE_DIR"

echo "1/5 Fetching \$REPO_URL @ \$GIT_REF into \$SRC_DIR..."
mkdir -p "\$SRC_DIR"
if [[ ! -d "\$SRC_DIR/.git" ]]; then
  git init "\$SRC_DIR" >/dev/null
  git -C "\$SRC_DIR" remote add origin "\$REPO_URL"
else
  git -C "\$SRC_DIR" remote set-url origin "\$REPO_URL"
fi
if ! git -C "\$SRC_DIR" fetch --depth 1 origin "\$GIT_REF"; then
  git -C "\$SRC_DIR" fetch --depth 50 origin main
  git -C "\$SRC_DIR" checkout --force "\$GIT_REF"
else
  git -C "\$SRC_DIR" checkout --force FETCH_HEAD
fi
git -C "\$SRC_DIR" clean -fd -e .godot >/dev/null

RESOLVED_SHA="\$(git -C "\$SRC_DIR" rev-parse --short HEAD)"
EXPECTED_VERSION="\$(tr -d '[:space:]' < "\$SRC_DIR/VERSION" 2>/dev/null || true)"
echo "Checked out \$RESOLVED_SHA (VERSION: \${EXPECTED_VERSION:-unknown})"

echo "2/5 Ensuring Godot \$GODOT_RELEASE Linux binary & Web-only export templates are cached..."
mkdir -p "\$HOME/.local/bin" "\$TPL_DIR"
if [[ ! -x "\$GODOT_BIN" ]] || ! "\$GODOT_BIN" --version 2>/dev/null | grep -q "^\$GODOT_TEMPLATE_DIR"; then
  TMP_GODOT="\$(mktemp -d)"
  echo "  Downloading Godot_v\${GODOT_RELEASE}_linux.x86_64.zip..."
  curl -fsSL "https://github.com/godotengine/godot/releases/download/\${GODOT_RELEASE}/Godot_v\${GODOT_RELEASE}_linux.x86_64.zip" \
    -o "\$TMP_GODOT/godot.zip"
  python3 - "\$TMP_GODOT/godot.zip" "\$GODOT_BIN" "Godot_v\${GODOT_RELEASE}_linux.x86_64" <<'PY'
import os, shutil, sys, zipfile
zip_path, out_bin, target = sys.argv[1], sys.argv[2], sys.argv[3]
with zipfile.ZipFile(zip_path) as zf:
    with zf.open(target) as src, open(out_bin, "wb") as dst:
        shutil.copyfileobj(src, dst)
os.chmod(out_bin, 0o755)
PY
  rm -rf "\$TMP_GODOT"
fi

if [[ ! -s "\$TPL_DIR/web_release.zip" && ! -s "\$TPL_DIR/web_nothreads_release.zip" ]]; then
  TMP_TPL="\$(mktemp -d)"
  echo "  Downloading Godot_v\${GODOT_RELEASE}_export_templates.tpz (extracting Web-only templates)..."
  curl -fsSL "https://github.com/godotengine/godot/releases/download/\${GODOT_RELEASE}/Godot_v\${GODOT_RELEASE}_export_templates.tpz" \
    -o "\$TMP_TPL/templates.tpz"
  python3 - "\$TMP_TPL/templates.tpz" "\$TPL_DIR" <<'PY'
import os, shutil, sys, zipfile
tpz_path, out_dir = sys.argv[1], sys.argv[2]
extracted = 0
with zipfile.ZipFile(tpz_path) as zf:
    for info in zf.infolist():
        if info.is_dir():
            continue
        name = info.filename
        if name.startswith("templates/web_") or name == "templates/version.txt":
            rel = os.path.basename(name)
            dest = os.path.join(out_dir, rel)
            with zf.open(info) as src, open(dest, "wb") as dst:
                shutil.copyfileobj(src, dst)
            extracted += 1
if extracted == 0:
    raise SystemExit("No Web templates found in export_templates.tpz")
print(f"  Extracted {extracted} Web template files into {out_dir}")
PY
  rm -rf "\$TMP_TPL"
fi

echo "3/5 Importing project resources & exporting Web release build..."
"\$GODOT_BIN" --headless --path "\$SRC_DIR" --import
rm -rf "\$HOME/catgame-backend/www_new"
mkdir -p "\$HOME/catgame-backend/www_new"
"\$GODOT_BIN" --headless --path "\$SRC_DIR" --export-release "Web" "\$HOME/catgame-backend/www_new/index.html"
cp "\$SRC_DIR"/web/manifest.webmanifest "\$SRC_DIR"/web/*.png "\$HOME/catgame-backend/www_new/"

if [[ -n "\$EXPECTED_VERSION" ]]; then
  if ! grep -aqF "\$EXPECTED_VERSION" "\$HOME/catgame-backend/www_new/index.pck"; then
    echo "Error: expected version '\$EXPECTED_VERSION' not found in exported index.pck" >&2
    exit 1
  fi
fi

echo "4/5 Updating ~/catgame-backend/www in-place & verifying Caddy mount..."
$install_snippet
echo "Cloud build verified: commit \$RESOLVED_SHA, VERSION \${EXPECTED_VERSION:-unknown}"
EOF
)"

  run_remote "$remote_cmd"

  echo "5/5 Running public HTTPS check..."
  verify_public_site
  echo "Done! Cloud deploy complete at ${SITE_URL%/}/"
}

if [[ "$MODE" == "cloud" ]]; then
  deploy_cloud
else
  deploy_local
fi
