# Odoo 20 - Render deployment image
FROM python:3.12-slim-bookworm

ENV DEBIAN_FRONTEND=noninteractive \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    ODOO_HOME=/opt/odoo \
    ODOO_SEED=/opt/odoo-seed \
    ODOO_DATA_DIR=/var/lib/odoo

# System libraries required by Odoo's Python dependencies + wkhtmltopdf (PDF reports)
RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential \
        ca-certificates curl gzip \
        libbz2-dev libffi-dev libjpeg62-turbo-dev libldap2-dev \
        liblzma-dev libmagic1 libncurses-dev libpq-dev libreadline-dev \
        libsasl2-dev libsqlite3-dev libssl-dev libxml2-dev libxslt1-dev \
        libzstd-dev zlib1g-dev \
        postgresql-client \
        wkhtmltopdf \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /opt/odoo

# Vendored Odoo source + custom addons
COPY vendor/odoo ./vendor/odoo
COPY custom-addons ./custom-addons

RUN python -m pip install --no-cache-dir --upgrade pip wheel \
    && python -m pip install --no-cache-dir -r vendor/odoo/requirements.txt

# Seed database dump (restored automatically on first boot) + entrypoint
COPY deploy/odoo-db.sql.gz /opt/odoo-seed/odoo-db.sql.gz
COPY deploy/docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh

# Filestore is baked into the image: free Render instances have no persistent disk,
# so this keeps attachments available after every deploy/restart.
COPY data/filestore/odoo /var/lib/odoo/filestore/odoo

RUN chmod +x /usr/local/bin/docker-entrypoint.sh \
    && mkdir -p /var/lib/odoo/sessions

EXPOSE 8069

ENTRYPOINT ["/usr/local/bin/docker-entrypoint.sh"]
