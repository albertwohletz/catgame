# Deploying the CatGame Backend on Google Cloud VM

This guide walks through setting up the CatGame FastAPI + PostgreSQL + Caddy + GCS Backup stack on your GCP Compute Engine VM.

## 1. DNS & Firewall Setup

1. **Reserve a static external IP** for your GCP VM (VPC Network → IP addresses) if you haven't already.
2. **Create a DNS `A` record** at your registrar/DNS provider pointing your chosen domain/subdomain (for example, `api.yourdomain.com`) to your VM's external IP.
3. **Allow HTTP (80) and HTTPS (443) traffic** in GCP:
   - In Compute Engine → VM instances → Edit your VM, check **Allow HTTP traffic** and **Allow HTTPS traffic** (or create a VPC firewall rule allowing TCP `80,443` from `0.0.0.0/0`).
   - Port `80` is needed so Caddy can automatically complete Let's Encrypt HTTP-01 TLS validation and redirect HTTP → HTTPS.

## 2. Google Cloud Storage (GCS) Bucket & Permissions

1. Create (or pick an existing) GCS bucket, e.g. `catgame-analytics-backups`.
2. Grant the VM's attached service account write access to that bucket:
   - Find your VM's Service Account email in Compute Engine → VM details.
   - In Cloud Storage → Buckets → `<your-bucket>` → Permissions → Grant Access → add the VM service account with role **Storage Object Admin** (`roles/storage.objectAdmin`).
   - Also verify your VM's **Access Scopes** include `Cloud Storage: Read Write` or `Allow full access to all Cloud APIs` (if your VM was created with default scopes, you can either update access scopes while the VM is stopped, or mount a service account JSON key file in `docker-compose.yml`).

## 3. Install Docker & Docker Compose on the VM

SSH into your VM (Ubuntu/Debian example):

```bash
curl -fsSL https://get.docker.com | sh
sudo usermod -aG docker "$USER"
# Log out and back in so docker group takes effect, then verify:
docker --version
docker compose version
```

## 4. Clone & Configure `catgame/backend`

```bash
git clone <your-catgame-repo-url> ~/catgame
cd ~/catgame/backend
cp .env.example .env
nano .env
```

Fill in `.env`:
- `API_DOMAIN=api.yourdomain.com`
- `POSTGRES_PASSWORD=<strong-random-password>`
- `ADMIN_USERNAME=admin`
- `ADMIN_PASSWORD=<strong-admin-password>`
- `GCS_BUCKET=<your-gcs-bucket-name>`

## 5. Start the Stack

```bash
cd ~/catgame/backend
docker compose up -d --build
```

Check logs to confirm Alembic ran migrations and Caddy provisioned your TLS certificate:

```bash
docker compose logs -f api caddy
```

Verify health and admin dashboard:
- Health check: `curl https://api.yourdomain.com/health` → `{"status":"ok"}`
- Balance Dashboard: open `https://api.yourdomain.com/admin` in your browser and sign in with `ADMIN_USERNAME` / `ADMIN_PASSWORD`.

## 6. Test the GCS Backup Immediately

```bash
docker compose run --rm backup python run_backup.py --once
```

You should see:
- `gs://<bucket>/catgame/pg_dumps/catgame_YYYYMMDD_HHMMSS.sql.gz`
- `gs://<bucket>/catgame/parquet/latest/{players,runs,run_days,run_events}.parquet`

## 7. Point the CatGame Godot Client at Your Domain

In `backend_client.gd` (at the root of the Godot project), set:

```gdscript
const DEFAULT_API_BASE_URL: String = "https://api.yourdomain.com"
```

Then export/deploy CatGame to itch.io as usual (`git tag deploy-... && git push --tags`).

## 8. Updating the Backend Later

```bash
cd ~/catgame
git pull
cd backend
docker compose up -d --build
```

`entrypoint.sh` runs `alembic upgrade head` automatically on startup.
