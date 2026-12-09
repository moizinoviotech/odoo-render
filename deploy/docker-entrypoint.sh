#!/usr/bin/env bash
set -euo pipefail

: "${DATABASE_URL:?DATABASE_URL is required (Render injects it from the Postgres service)}"

PORT="${PORT:-8069}"
ADMIN_PASSWD="${ADMIN_PASSWD:-admin}"
ODOO_DATA_DIR="${ODOO_DATA_DIR:-/var/lib/odoo}"
ODOO_CONF="${ODOO_CONF:-/tmp/odoo.conf}"

# --- Build odoo.conf from DATABASE_URL ---------------------------------------
python3 - "$DATABASE_URL" "$ODOO_CONF" "$PORT" "$ADMIN_PASSWD" "$ODOO_DATA_DIR" <<'PY'
import sys
import urllib.parse

url = urllib.parse.urlparse(sys.argv[1])
conf_path, port, admin_passwd, data_dir = sys.argv[2], sys.argv[3], sys.argv[4], sys.argv[5]
name = (url.path or "/odoo").lstrip("/") or "odoo"
conf = f"""[options]
admin_passwd = {admin_passwd}
db_host = {url.hostname or '127.0.0.1'}
db_port = {url.port or 5432}
db_user = {urllib.parse.unquote(url.username or 'odoo')}
db_password = {urllib.parse.unquote(url.password or '')}
db_name = {name}
dbfilter = ^{name}$
addons_path = /opt/odoo/vendor/odoo/addons,/opt/odoo/custom-addons
data_dir = {data_dir}
http_interface = 0.0.0.0
http_port = {port}
list_db = False
workers = 0
max_cron_threads = 1
db_maxconn = 5
proxy_mode = True
log_level = info
"""
with open(conf_path, "w", encoding="utf-8") as fh:
    fh.write(conf)
PY

DB_NAME=$(python3 -c 'import sys,urllib.parse as u; print((u.urlparse(sys.argv[1]).path or "/odoo").lstrip("/") or "odoo")' "$DATABASE_URL")

# --- Wait for Postgres -------------------------------------------------------
echo "Waiting for database..."
for i in $(seq 1 90); do
    if psql "$DATABASE_URL" -tAc "SELECT 1" >/dev/null 2>&1; then
        echo "Database is up."
        break
    fi
    if [ "$i" -eq 90 ]; then
        echo "Database not reachable after 180s" >&2
        exit 1
    fi
    sleep 2
done

# --- Seed the database on first boot ----------------------------------------
if [ "$(psql "$DATABASE_URL" -tAc "SELECT to_regclass('public.ir_module_module') IS NOT NULL")" != "t" ]; then
    echo "Empty database detected - restoring seed from /opt/odoo-seed/odoo-db.sql.gz ..."
    gunzip -c /opt/odoo-seed/odoo-db.sql.gz | psql "$DATABASE_URL" -q
    echo "Seed restore finished."
else
    echo "Database already initialized - skipping seed restore."
fi

# --- Keep the baked-in filestore in sync with the DB name -------------------
if [ "$DB_NAME" != "odoo" ] && [ -d "$ODOO_DATA_DIR/filestore/odoo" ] && [ ! -d "$ODOO_DATA_DIR/filestore/$DB_NAME" ]; then
    cp -a "$ODOO_DATA_DIR/filestore/odoo" "$ODOO_DATA_DIR/filestore/$DB_NAME"
fi

# --- Point Odoo at the public Render URL -------------------------------------
if [ -n "${RENDER_EXTERNAL_URL:-}" ]; then
    psql "$DATABASE_URL" -tAc \
        "UPDATE ir_config_parameter SET value = '${RENDER_EXTERNAL_URL}' WHERE key = 'web.base.url'" >/dev/null 2>&1 || true
fi

echo "Starting Odoo on 0.0.0.0:${PORT} (db: ${DB_NAME}) ..."
exec python3 /opt/odoo/vendor/odoo/odoo-bin -c "$ODOO_CONF"
