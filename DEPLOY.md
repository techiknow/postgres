# PostgreSQL Shared Stack Deployment (`postgres`)

This repository builds PostgreSQL from source into a hardened, non-root multi-stage container for Dockge deployment as a **shared internal backing service** on `services_net`.

## Architecture Invariants

- **Stack directory**: `/opt/stacks/postgres`
- **Container name**: `postgres`
- **Network**: External internal bridge `services_net` **only** (zero host port bindings; not attached to `proxy_net`)
- **Internal DNS**: Consuming app stacks connect to `postgres:5432` over `services_net`
- **Persistence**: Named volume `postgres_data` mounted at `/var/lib/postgresql/data`
- **Authentication**: `scram-sha-256` enforced for all TCP connections

---

## 1. Host Prerequisites

Create the shared internal services network once on the Docker host (if not already present):

```sh
docker network create services_net
```

---

## 2. Stack Setup (`/opt/stacks/postgres`)

Clone the repository into `/opt/stacks/postgres` (or add it via Dockge `addGitSource`):

```sh
cd /opt/stacks/postgres
cp .env.example .env
chmod 600 .env
```

Edit `.env` and set a strong `POSTGRES_PASSWORD`. Optionally create `./initdb/` if you want one-time `.sql` or `.sh` scripts executed during initial cluster creation.

---

## 3. Build & Start

```sh
GIT_HASH=$(git rev-parse --short HEAD) docker compose up -d --build
```

Verify container health and compiled version:

```sh
docker compose ps
docker exec postgres psql -U postgres -c "SELECT version();"
```

---

## 4. Multi-Tenant App Provisioning

Isolate each consuming application with its own database and least-privilege role:

```sh
docker exec -i postgres psql -U postgres <<'SQL'
CREATE ROLE myapp_user LOGIN PASSWORD 'strong-app-password';
CREATE DATABASE myapp_db OWNER myapp_user;
REVOKE ALL ON DATABASE myapp_db FROM PUBLIC;
SQL
```

In the consuming application's `compose.yml`, join `services_net`:

```yaml
services:
  app:
    networks:
      - proxy_net
      - services_net

networks:
  proxy_net:
    external: true
  services_net:
    external: true
```

And configure its `.env`:

```dotenv
DATABASE_URL=postgresql://myapp_user:strong-app-password@postgres:5432/myapp_db
```

---

## 5. Backups & Monitoring

- **Logical backup**:
  ```sh
  docker exec postgres pg_dumpall -U postgres | gzip > "pg_backup_$(date +%Y%m%d_%H%M%S).sql.gz"
  ```
- **Health monitoring**: Container health is checked every 30s via `pg_isready`. For Uptime Kuma (if attached to `services_net`), add a **TCP Port** or **PostgreSQL** monitor targeting `postgres:5432`.
