#!/bin/sh
set -eu

# Allow passing flags directly to postgres (e.g., `-c max_connections=200`)
if [ "${1#-}" != "$1" ]; then
  set -- postgres "$@"
fi

if [ "$1" = "postgres" ]; then
  PGDATA="${PGDATA:-/var/lib/postgresql/data}"
  POSTGRES_USER="${POSTGRES_USER:-postgres}"
  POSTGRES_DB="${POSTGRES_DB:-$POSTGRES_USER}"

  mkdir -p "$PGDATA"
  chmod 700 "$PGDATA"

  if [ ! -s "$PGDATA/PG_VERSION" ]; then
    if [ -z "${POSTGRES_PASSWORD:-}" ]; then
      echo "ERROR: POSTGRES_PASSWORD must be set when initializing a new database cluster." >&2
      exit 1
    fi

    pwfile="$(mktemp)"
    chmod 600 "$pwfile"
    printf '%s' "$POSTGRES_PASSWORD" > "$pwfile"

    # shellcheck disable=SC2086
    initdb \
      -D "$PGDATA" \
      --username="$POSTGRES_USER" \
      --pwfile="$pwfile" \
      --encoding=UTF8 \
      --auth-host=scram-sha-256 \
      --auth-local=trust \
      ${POSTGRES_INITDB_ARGS:-}

    rm -f "$pwfile"

    {
      echo ""
      echo "# Container network settings"
      echo "listen_addresses = '*'"
      echo "password_encryption = 'scram-sha-256'"
    } >> "$PGDATA/postgresql.conf"

    {
      echo ""
      echo "# Allow SCRAM-SHA-256 connections over Docker internal networks"
      echo "host all all all scram-sha-256"
    } >> "$PGDATA/pg_hba.conf"

    pg_ctl -D "$PGDATA" -o "-c listen_addresses=''" -w start

    if [ "$POSTGRES_DB" != "postgres" ]; then
      psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname postgres <<-EOSQL
        CREATE DATABASE "$POSTGRES_DB";
EOSQL
    fi

    if [ -d /docker-entrypoint-initdb.d ]; then
      for f in /docker-entrypoint-initdb.d/*; do
        [ -e "$f" ] || continue
        case "$f" in
          *.sh)
            echo "$0: running $f"
            sh "$f"
            ;;
          *.sql)
            echo "$0: running $f"
            psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" -f "$f"
            ;;
          *)
            echo "$0: ignoring $f"
            ;;
        esac
      done
    fi

    pg_ctl -D "$PGDATA" -m fast -w stop
  fi
fi

exec "$@"
