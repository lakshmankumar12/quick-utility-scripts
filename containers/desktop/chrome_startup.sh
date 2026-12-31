#!/bin/bash
set -e

NOVNC_PORT="${PORT:-6080}"
NOVNC_PASSWORD="${PASSWORD:-novncpass}"
SSL_ENABLE="${SSL_ENABLE:-false}"
SSL_CERT_PATH="${SSL_CERT_PATH:-/certs/fullchain.pem}"
SSL_KEY_PATH="${SSL_KEY_PATH:-/certs/privkey.pem}"

echo "Starting supervisord..."

cp /usr/share/novnc/vnc.html /usr/share/novnc/index.html
echo "Start setup password"
x11vnc -storepasswd "$NOVNC_PASSWORD" /tmp/vnc.pass

ARCH=$(dpkg --print-architecture)
if [ "$ARCH" = "amd64" ]; then
    CHROME_CMD="/usr/bin/google-chrome-stable"
elif [ "$ARCH" = "arm64" ]; then
    CHROME_CMD="/usr/bin/chromium"
else
    echo "Unsupported arch: $ARCH"
    exit 1
fi

# Proxy: CHROME_PROXY (e.g. socks5://tor-proxy:9050); empty or "none" = direct
PROXY_ARG=""
if [ -n "${CHROME_PROXY:-}" ] && [ "${CHROME_PROXY}" != "none" ]; then
    echo "Chrome proxy: $CHROME_PROXY"
    PROXY_ARG="--proxy-server=\"$CHROME_PROXY\" "
else
    echo "Chrome proxy: none (direct)"
fi
sed -i "s|command=.*chrome.*|command=$CHROME_CMD --no-sandbox --disable-infobars --disable-crash-reporter --disable-fre --no-first-run --disable-default-apps --no-default-browser-check --disable-gpu --restore-last-session --remote-debugging-port=9222 --user-data-dir=/config --disable-dev-shm-usage --display=:99 --window-size=1280,1024 ${PROXY_ARG}about:blank|" /etc/supervisor/supervisord.conf

if [ "$SSL_ENABLE" = "true" ] && [ -f "$SSL_CERT_PATH" ] && [ -f "$SSL_KEY_PATH" ]; then
    echo "Starting noVNC with SSL on port $NOVNC_PORT"
    sed -i "s|command=.*novnc.*|command=/usr/bin/websockify --web /usr/share/novnc/ --cert=$SSL_CERT_PATH --key=$SSL_KEY_PATH --ssl-only $NOVNC_PORT localhost:5900|" /etc/supervisor/supervisord.conf
else
    echo "Starting noVNC without SSL on port $NOVNC_PORT"
    sed -i "s|command=.*novnc.*|command=/usr/bin/websockify --web /usr/share/novnc/ $NOVNC_PORT localhost:5900|" /etc/supervisor/supervisord.conf
fi
# A recreated container reuses the /config profile; a lock naming the old container makes Chrome exit 21
rm -f /config/SingletonLock /config/SingletonSocket /config/SingletonCookie

# CDP: Chrome binds 127.0.0.1:9222 only; relay 0.0.0.0:9223 -> 9222 for the published port
if [ -f /cdp_relay.py ]; then
    echo "Starting CDP relay on 9223"
    (while true; do python3 /cdp_relay.py; sleep 2; done) &
fi

exec /usr/bin/supervisord -c /etc/supervisor/supervisord.conf
