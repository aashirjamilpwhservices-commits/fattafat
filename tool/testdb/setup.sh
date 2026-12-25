#!/usr/bin/env bash
# Builds a fresh FattaFat test database on local PostgreSQL 16 with every migration.
# Usage: tool/testdb/setup.sh <work dir> [last migration to include, e.g. 20261231000001]
# Files ending in _after_upload.sql are skipped unless AFTER_UPLOAD=1.
# Test only: it never talks to the live project.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd); repo=$(cd "$here/../.." && pwd)
work=${1:?work dir}; upto=${2:-99999999999999}
bin=/usr/lib/postgresql/16/bin; port=${PGPORT:-54329}
mkdir -p "$work"
# The pg_net stand-in
install -m 644 "$here"/ext/pg_net.control "$here"/ext/pg_net--0.10.sql /usr/share/postgresql/16/extension/
if [ -f "$work/pg/postmaster.pid" ]; then su postgres -s /bin/sh -c "$bin/pg_ctl -D '$work/pg' -m fast stop" >/dev/null || true; fi
rm -rf "$work/pg" "$work/sock"; mkdir -p "$work/sock"
id -u postgres >/dev/null 2>&1 || useradd -r -M postgres
chown -R postgres "$work/sock"; mkdir "$work/pg"; chown postgres "$work/pg"
su postgres -s /bin/sh -c "$bin/initdb -D '$work/pg' -U postgres --auth=trust -E UTF8 --locale=C.UTF-8 >/dev/null"
cat >> "$work/pg/postgresql.conf" <<CONF
port = $port
listen_addresses = '127.0.0.1'
unix_socket_directories = '$work/sock'
timezone = 'UTC'
wal_level = logical
fsync = off
CONF
su postgres -s /bin/sh -c "$bin/pg_ctl -D '$work/pg' -l '$work/pg/server.log' -w start >/dev/null"
psql() { command psql -X -q -v ON_ERROR_STOP=1 -h "$work/sock" -p "$port" -U postgres "$@"; }
psql -d postgres -c "create database fattafat"
psql -d fattafat -f "$here/supabase_shim.sql" >/dev/null
for f in "$repo"/supabase/migrations/*.sql; do
  n=$(basename "$f"); [[ "${n%%_*}" > "$upto" ]] && continue
  # A part that runs only after a new zip is live, unless AFTER_UPLOAD=1
  [[ "$n" == *_after_upload.sql && "${AFTER_UPLOAD:-0}" != 1 ]] && { echo "skipped $n"; continue; }
  echo "migration $n"; psql -d fattafat -f "$f" >/dev/null
done
psql -d fattafat -f "$here/realtime.sql" >/dev/null
echo "test database ready on port $port"
