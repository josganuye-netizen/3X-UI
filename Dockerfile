FROM ubuntu:22.04

ENV DEBIAN_FRONTEND=noninteractive

# 1. Pasang paket sistem yang dibutuhkan oleh Xray, Nginx, HAProxy, dan Cloudflared
RUN apt-get update && apt-get install -y --no-install-recommends \
    wget curl ca-certificates bash procps psmisc net-tools iproute2 \
    libatomic1 openssl util-linux nginx haproxy certbot vnstat jq socat cron tzdata \
    && rm -rf /var/lib/apt/lists/*

# 2. Pasang binary Cloudflared terbaru dari rilis resmi GitHub
RUN curl -fsSL -o /usr/local/bin/cloudflared \
    https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64 \
    && chmod +x /usr/local/bin/cloudflared

# 3. Pasang 3X-UI (sudah mencakup binary Xray-core) dari rilis resmi GitHub
RUN mkdir -p /usr/local/x-ui /etc/x-ui && cd /usr/local/x-ui && \
    curl -fL "https://github.com/MHSanaei/3x-ui/releases/latest/download/x-ui-linux-amd64.tar.gz" -o x-ui.tar.gz && \
    tar -xzf x-ui.tar.gz && rm -f x-ui.tar.gz && \
    mv x-ui/* . && rmdir x-ui && \
    chmod +x x-ui bin/xray-linux-amd64 && \
    ln -sf /usr/local/x-ui/x-ui /usr/bin/x-ui

# 4. Salin entrypoint start.sh
COPY start.sh /start.sh
RUN chmod +x /start.sh

EXPOSE 2053 80 443 8880 8443

CMD ["/start.sh"]
