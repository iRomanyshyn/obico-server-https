# Obico Self-Hosted on VPS with HTTPS (Caddy)

This guide keeps the **official Obico `docker-compose.yml` unchanged** and adds production-ready behavior through:

- `docker-compose.override.yml`
- `.env`
- `infra/Caddyfile`
- `scripts/bootstrap-obico.sh`

## 1) Prerequisites

1. A VPS with Docker Engine + Docker Compose plugin (v2.24+ recommended for `!override` support).
2. A DNS `A` record pointing your domain (for example `obico.example.com`) to your VPS public IP.
3. Ports `80` and `443` open in the VPS firewall/security group.

## 2) Prepare environment

From the repository root:

```bash
cp .env.example .env
```

Edit `.env` and set at minimum:

- `OBICO_DOMAIN`
- `OBICO_ALLOWED_HOSTS`
- `OBICO_CSRF_TRUSTED_ORIGINS`
- `OBICO_ADMIN_PASSWORD` (strong, unique)

## 3) What the override does

`docker-compose.override.yml` adds:

- **Caddy** reverse proxy with automatic TLS certificates.
- App hardening settings through environment variables.
- Persistent Caddy volumes for certificates/config.
- Forced internal-only `web` networking (`ports: !override []`).
- `restart: unless-stopped` policy.

The Caddy reverse proxy sends traffic to `web:3334` inside the Docker network. The override explicitly clears upstream published `web` ports, so `3334` is no longer reachable from the public interface and is only available to internal compose services in the same project network (even without explicit `expose`).

## 4) Start and initialize

Run:

```bash
./scripts/bootstrap-obico.sh
```

The script:

1. Verifies `.env` exists.
2. Pulls images and starts stack (`docker compose up -d`).
3. Runs migrations and `collectstatic`.
4. Creates the Django superuser if it does not already exist.

## 5) Post-deployment checks

- `docker compose ps` shows `web` and `caddy` running.
- Open `https://<your-domain>` and confirm valid HTTPS certificate.
- Login with the credentials from `.env`.

## 6) Security hardening checklist

- Keep the server patched (`apt update && apt upgrade` on Debian/Ubuntu).
- Restrict SSH (keys only, disable password auth, optionally change port, use fail2ban).
- Enable firewall (`ufw`/cloud firewall) and allow only `22`, `80`, `443`.
- Use strong, unique `OBICO_ADMIN_PASSWORD`.
- Backup Docker volumes and `.env` regularly.
- Consider external monitoring and alerting.

## 7) Updates

To update services later:

```bash
docker compose pull
docker compose up -d
docker compose exec -T web python manage.py migrate
```

## 8) Rollback

If a new image causes issues:

1. Pin image tags in compose files.
2. `docker compose up -d` with previously known-good tags.
3. Restore backups if data/schema compatibility is broken.
