ARG MTM_TAG=latest
FROM ghcr.io/2gt-media-group-llc/mikrotik-manager-nginx:${MTM_TAG} AS web
RUN mkdir /mtm-config && cp /etc/nginx/mtm-app.conf /mtm-config/ && \
    for f in mtm-https.conf static-app.conf; do if [ -f "/etc/nginx/$f" ]; then cp "/etc/nginx/$f" /mtm-config/; fi; done
FROM redis:7-alpine AS redis
FROM influxdb:2.7 AS metrics
USER root
RUN mkdir /metrics && cp -L "$(command -v influx)" "$(command -v influxd)" /metrics/ && \
    for b in /metrics/influx*; do ldd "$b" 2>/dev/null | awk '/=> \// {print $3} /^\s*\/|^[ \t]*\/lib/ {print $1}' | xargs -r cp -L -t /metrics; done

FROM ghcr.io/2gt-media-group-llc/mikrotik-manager-backend:${MTM_TAG}
USER root
LABEL org.opencontainers.image.source="https://github.com/crywolf203/mikrotik-manager-unraid"
RUN apk add --no-cache bash tini su-exec nginx certbot curl postgresql17 postgresql17-client libstdc++ && \
    mkdir -p /run/postgresql /var/cache/nginx && chown postgres /run/postgresql && \
    rm -rf /app/data /app/backups /certs && ln -s /config/data /app/data && ln -s /config/backups /app/backups && ln -s /config/certs /certs
COPY --from=metrics /metrics /opt/metrics
COPY --from=redis /usr/local/bin/redis-server /usr/local/bin/
COPY --from=web /usr/share/nginx/html /usr/share/nginx/html
COPY --from=web /mtm-config/ /etc/nginx/
COPY --from=web /etc/nginx/conf.d/default.conf /etc/nginx/http.d/default.conf
COPY --from=web /entrypoint.sh /web.sh
RUN sed -i '/^[[:space:]]*ssl_session_cache /d' /etc/nginx/nginx.conf && sed -i 's/backend:3001/127.0.0.1:3001/g' /etc/nginx/mtm-app.conf && redis-server --version && postgres --version
COPY start.sh /start.sh
ENV BACKEND_UPSTREAM=127.0.0.1:3001 NODE_ENV=production PORT=3001 HTTPS_PORT=443 NETFLOW_BIND_PORT=2055
VOLUME ["/config"]
EXPOSE 443 2055/udp
HEALTHCHECK --interval=15s --timeout=5s --start-period=120s CMD curl -kfSs https://127.0.0.1/api/health >/dev/null || exit 1
ENTRYPOINT ["/sbin/tini","-s","--","/bin/bash","/start.sh"]
CMD []
