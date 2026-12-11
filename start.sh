#!/bin/bash
set -e

# 1. Buat wrapper systemctl agar container Railway tanpa systemd tetap kompatibel
if [ ! -f /usr/bin/systemctl.real ] && [ -f /usr/bin/systemctl ]; then
    mv /usr/bin/systemctl /usr/bin/systemctl.real
fi

cat << 'SHIM' > /usr/bin/systemctl
#!/bin/bash
ACTION="$1"
SVC="${2%.service}"

case "$ACTION" in
    daemon-reload|enable|disable|mask|unmask)
        exit 0 ;;
    is-active)
        pgrep -x "$SVC" >/dev/null 2>&1 && echo "active" && exit 0 || echo "inactive" && exit 3 ;;
    stop)
        pkill -x "$SVC" >/dev/null 2>&1 || true
        exit 0 ;;
    restart|start|reload)
        if [ "$SVC" = "nginx" ]; then
            pkill -9 -x nginx >/dev/null 2>&1 || true
            while pgrep -x nginx >/dev/null 2>&1; do sleep 0.2; done
            /usr/sbin/nginx >/var/log/nginx/startup.log 2>&1 || true
            exit 0
        fi
        if [ "$SVC" = "x-ui" ]; then
            pkill -f "/usr/local/x-ui/x-ui" >/dev/null 2>&1 || true
            sleep 0.5
            nohup /usr/local/x-ui/x-ui run >/var/log/x-ui.log 2>&1 &
            exit 0
        fi
        service "$SVC" "$ACTION" >/dev/null 2>&1 || service "$SVC" start >/dev/null 2>&1 || true
        exit 0 ;;
    *)
        exit 0 ;;
esac
SHIM
chmod +x /usr/bin/systemctl

# 2. Konfigurasi awal kredensial & port panel 3X-UI (opsional via Railway Variables)
PANEL_PORT="${PANEL_PORT:-2053}"
PANEL_USER="${PANEL_USER:-admin}"
PANEL_PASS="${PANEL_PASS:-admin}"

/usr/local/x-ui/x-ui setting -port "$PANEL_PORT" -username "$PANEL_USER" -password "$PANEL_PASS" >/dev/null 2>&1 || true

# 3. Jalankan HAProxy & Nginx jika konfigurasi tersedia
mkdir -p /run/haproxy /var/log/nginx
if [ -f /etc/haproxy/haproxy.cfg ]; then
    /usr/sbin/haproxy -f /etc/haproxy/haproxy.cfg -D -p /run/haproxy.pid || true
fi
if [ -f /etc/nginx/nginx.conf ]; then
    /usr/sbin/nginx >/var/log/nginx/startup.log 2>&1 || true
fi

# 4. Jalankan Cloudflare Tunnel jika variabel CF_TOKEN diisi di Railway
if [ -n "$CF_TOKEN" ] && ! pgrep -x cloudflared >/dev/null 2>&1; then
    nohup /usr/local/bin/cloudflared tunnel --no-autoupdate run --token "$CF_TOKEN" >/var/log/cloudflared.log 2>&1 &
fi

# 5. Jalankan 3X-UI sebagai proses utama agar log tampil langsung di Deploy Logs Railway
echo "Starting 3X-UI Panel on port ${PANEL_PORT}..."
exec /usr/local/x-ui/x-ui run
