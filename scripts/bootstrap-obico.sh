#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

if [[ ! -f .env ]]; then
  echo "[bootstrap] .env not found. Creating it from .env.example..."
  cp .env.example .env
  echo "[bootstrap] Edit .env first, then rerun this script."
  exit 1
fi

echo "[bootstrap] Pulling latest images..."
docker compose pull

echo "[bootstrap] Starting Obico + Caddy stack..."
docker compose up -d

echo "[bootstrap] Waiting for web container health..."
for _ in {1..30}; do
  if docker compose ps --format json | grep -q '"Service":"web"'; then
    break
  fi
  sleep 2
done

echo "[bootstrap] Running database migrations..."
docker compose exec -T web python manage.py migrate

echo "[bootstrap] Collecting static files..."
docker compose exec -T web python manage.py collectstatic --noinput

ADMIN_USERNAME="${OBICO_ADMIN_USERNAME:-admin}"
ADMIN_EMAIL="${OBICO_ADMIN_EMAIL:-admin@example.com}"
ADMIN_PASSWORD="${OBICO_ADMIN_PASSWORD:-}"

if [[ -z "${ADMIN_PASSWORD}" ]]; then
  echo "[bootstrap] OBICO_ADMIN_PASSWORD is required in .env"
  exit 1
fi

echo "[bootstrap] Creating Django superuser (idempotent check)..."
docker compose exec -T \
  -e DJANGO_SUPERUSER_USERNAME="${ADMIN_USERNAME}" \
  -e DJANGO_SUPERUSER_EMAIL="${ADMIN_EMAIL}" \
  -e DJANGO_SUPERUSER_PASSWORD="${ADMIN_PASSWORD}" \
  web python manage.py shell -c '
from django.contrib.auth import get_user_model
from os import getenv
User = get_user_model()
username = getenv("DJANGO_SUPERUSER_USERNAME") or "admin"
email = getenv("DJANGO_SUPERUSER_EMAIL") or "admin@example.com"
password = getenv("DJANGO_SUPERUSER_PASSWORD")
if not User.objects.filter(username=username).exists():
    if not password:
        raise SystemExit("DJANGO_SUPERUSER_PASSWORD is required")
    User.objects.create_superuser(username=username, email=email, password=password)
    print("Superuser created")
else:
    print("Superuser already exists")
'

echo "[bootstrap] Done. Open https://${OBICO_DOMAIN}"
