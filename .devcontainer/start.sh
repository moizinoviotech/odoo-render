#!/usr/bin/env bash
# Runs every time the Codespace starts: brings up PostgreSQL + Odoo.
set -euo pipefail
cd "$(dirname "$0")/.."

PORT=8069
PGDATA="$HOME/.pgdata"
PGBIN="$(ls -d /usr/lib/postgresql/*/bin | sort -V | tail -1)"
export PATH="$PGBIN:$PATH"

# --- PostgreSQL -------------------------------------------------------------
if [ ! -f "$PGDATA/PG_VERSION" ]; then
    echo "Initializing PostgreSQL cluster..."
    initdb -D "$PGDATA" -U odoo --auth=trust -E UTF8 --locale=C >/dev/null
fi
if ! pg_ctl -D "$PGDATA" status >/dev/null 2>&1; then
    pg_ctl -D "$PGDATA" -o "-p 5432 -h 127.0.0.1 -k /tmp" -l /tmp/postgres.log -w start
fi

if ! psql -h 127.0.0.1 -U odoo -d postgres -tAc "SELECT 1 FROM pg_database WHERE datname = 'odoo'" | grep -q 1; then
    createdb -h 127.0.0.1 -U odoo odoo
fi

# --- Seed the database on first boot ---------------------------------------
if [ "$(psql -h 127.0.0.1 -U odoo -d odoo -tAc "SELECT to_regclass('public.ir_module_module') IS NOT NULL")" != "t" ]; then
    echo "Restoring seed database..."
    gunzip -c deploy/odoo-db.sql.gz | psql -h 127.0.0.1 -U odoo -d odoo -q
    echo "Seed restore finished."
fi

# --- Odoo -------------------------------------------------------------------
cat > /tmp/odoo.conf <<EOF
[options]
admin_passwd = ${ADMIN_PASSWD:-admin}
db_host = 127.0.0.1
db_port = 5432
db_user = odoo
db_password = false
db_name = odoo
dbfilter = ^odoo$
addons_path = $PWD/vendor/odoo/addons,$PWD/custom-addons
data_dir = $PWD/data
http_interface = 0.0.0.0
http_port = $PORT
list_db = False
workers = 0
max_cron_threads = 1
db_maxconn = 5
proxy_mode = True
log_level = info
EOF

if ! curl -s -o /dev/null "http://127.0.0.1:$PORT/web/login"; then
    echo "Starting Odoo..."
    nohup python vendor/odoo/odoo-bin -c /tmp/odoo.conf > /tmp/odoo.log 2>&1 &
fi

# --- Make the forwarded port public -----------------------------------------
if command -v gh >/dev/null 2>&1 && [ -n "${CODESPACE_NAME:-}" ]; then
    gh codespace ports visibility "$PORT:public" -c "$CODESPACE_NAME" >/dev/null 2>&1 || true
fi

echo "Odoo start ho raha hai: http://localhost:$PORT"
