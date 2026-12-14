#!/usr/bin/env bash
set -euo pipefail

CONF_DIR="/home/varun/serverConf"
VENV_DIR="/home/varun/pscapp"
APP_DIR="/home/varun/apiapp"

echo "=== 1. Installing system packages ==="
sudo apt-get update -y
sudo apt-get install -y python3-venv python3-pip nginx postgresql redis-server git unzip

echo "=== 2. Setting up Python virtualenv ==="
if [ ! -d "$VENV_DIR" ]; then
    python3 -m venv "$VENV_DIR"
fi
source "$VENV_DIR/bin/activate"
pip install --upgrade pip
if [ -f "$CONF_DIR/pscappVenvInstallFile" ]; then
    pip install -r "$CONF_DIR/pscappVenvInstallFile" || true
fi
pip install gunicorn

echo "=== 3. Installing systemd gunicorn services & sockets ==="
for f in "$CONF_DIR"/gunicorn*.service "$CONF_DIR"/gunicorn*.socket; do
    [ -e "$f" ] || continue
    sudo cp "$f" /etc/systemd/system/
done
sudo systemctl daemon-reload

for s in "$CONF_DIR"/gunicorn*.socket; do
    [ -e "$s" ] || continue
    name="$(basename "$s")"
    sudo systemctl enable "$name"
    sudo systemctl restart "$name"
done

for svc in "$CONF_DIR"/gunicorn*.service; do
    [ -e "$svc" ] || continue
    name="$(basename "$svc")"
    sudo systemctl enable "$name"
    sudo systemctl restart "$name"
done

echo "=== 4. Installing Nginx configurations ==="
for site in default fisattimet fisattimetableweb pscapi pscweb; do
    if [ -f "$CONF_DIR/$site" ]; then
        sudo cp "$CONF_DIR/$site" "/etc/nginx/sites-available/$site"
        sudo ln -sf "/etc/nginx/sites-available/$site" "/etc/nginx/sites-enabled/$site"
    fi
done
sudo nginx -t
sudo systemctl enable nginx
sudo systemctl restart nginx

echo "=== 5. Running Django migrations & staticfiles ==="
if [ -f "$APP_DIR/manage.py" ]; then
    cd "$APP_DIR"
    "$VENV_DIR/bin/python" manage.py migrate --noinput
    "$VENV_DIR/bin/python" manage.py collectstatic --noinput || true
fi

echo "=== Server setup complete! ==="
