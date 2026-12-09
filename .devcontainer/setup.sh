#!/usr/bin/env bash
# One-time setup when the Codespace is created.
set -euo pipefail
cd "$(dirname "$0")/.."

sudo apt-get update
sudo apt-get install -y --no-install-recommends \
    postgresql postgresql-client \
    wkhtmltopdf \
    build-essential libbz2-dev libffi-dev libjpeg62-turbo-dev libldap2-dev libldap-2.5-0 \
    liblzma-dev libmagic1 libncurses-dev libpq-dev libreadline-dev \
    libsasl2-dev libsqlite3-dev libssl-dev libxml2-dev libxslt1-dev \
    libzstd-dev zlib1g-dev \
    gzip curl

python -m pip install --upgrade pip wheel
python -m pip install -r vendor/odoo/requirements.txt

echo "Codespace setup complete."
