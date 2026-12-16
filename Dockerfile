ARG WEB
ARG BACKEND
ARG POSTGRES
ARG REDIS
ARG INFLUXDB
FROM ghcr.io/crywolf203/mikrotik-manager-unraid@sha256:cafef100e5123f6f1335fd965e7949dbc5caee379646a2a5e577063ddd5cdb13 AS compat
USER root
RUN mkdir -p /usr/share/icu && mkdir /extras && cp -a /usr/lib/*.so.* /extras/ && cp -a /lib/lib*.so.* /extras/

FROM ${BACKEND} AS app
USER root
RUN mkdir /node-libs && cp "$(command -v setcap)" /node-libs/setcap && mkdir -p /usr/share/arp-scan && cp -a /usr/lib/*.so.* /node-libs/ && cp -a /lib/lib*.so.* /node-libs/

FROM ${POSTGRES} AS database
USER root
RUN mkdir -p /usr/share/icu && ls -lR /usr/share/icu | head -20
FROM ${REDIS} AS redis
FROM ${INFLUXDB} AS metrics
USER root
RUN mkdir /metrics && cp -L "$(command -v influx)" "$(command -v influxd)" /metrics/ && \
    for b in /metrics/influx*; do ldd "$b" 2>/dev/null | awk '/=> \// {print $3} /^\s*\/|^[ \t]*\/lib/ {print $1}' | xargs -r cp -L -t /metrics; done


FROM ${WEB}
USER root
ARG LOCK_ID
ARG VERSION
LABEL org.opencontainers.image.source="https://github.com/crywolf203/mikrotik-manager-unraid" \
      org.opencontainers.image.version="${VERSION}" io.crywolf203.mtm.lock="${LOCK_ID}"
COPY --from=database /usr/share/icu/ /usr/share/icu/
COPY --from=compat /usr/share/icu/ /opt/legacy-icu/
COPY --from=compat /extras/ /opt/legacy/
COPY --from=compat /usr/libexec/postgresql17/ /usr/libexec/postgresql17/
COPY --from=compat /usr/lib/postgresql17/ /usr/lib/postgresql17/
COPY --from=compat /usr/share/postgresql17/ /usr/share/postgresql17/
COPY --from=compat /bin/bash /bin/bash
COPY --from=compat /sbin/tini /sbin/tini
COPY --from=compat /usr/bin/curl /opt/tools/curl
COPY --from=database /usr/local/ /opt/pg/
COPY --from=database /usr/lib/ /opt/pg-libs/
COPY --from=database /lib/ /opt/pg-sys/
COPY --from=redis /usr/local/bin/redis-server /opt/redis/redis-server
COPY --from=redis /usr/lib/ /opt/redis/lib/
COPY --from=metrics /metrics /opt/metrics
COPY --from=app /app /app
COPY --from=app /node-libs/ /opt/backend/
COPY --from=app /usr/local/bin/node /opt/backend/node
COPY --from=app /usr/bin/arp-scan /usr/bin/arp-scan
COPY --from=app /usr/share/arp-scan /usr/share/arp-scan
RUN set -eu; \
    for lib in libreadline libncursesw libtinfo; do for f in /opt/legacy/$lib.so.*; do if [ -f "$f" ] && [ ! -e "/usr/lib/${f##*/}" ]; then ln -s "$f" /usr/lib/; fi; done; done; \
    printf '%s\n' '#!/bin/sh' 'LD_LIBRARY_PATH=/opt/legacy exec /opt/tools/curl "$@"' > /usr/local/bin/curl; chmod +x /usr/local/bin/curl; \
    addgroup -S -g 70 postgres; adduser -S -D -H -u 70 -G postgres postgres; \
    adduser -S -D -H -u 100 -G nginx appuser; \
    mkdir -p /run/postgresql; chown postgres /run/postgresql; \
    rm -rf /app/data /app/backups /certs; ln -s /config/data /app/data; ln -s /config/backups /app/backups; ln -s /config/certs /certs; \
    sed -i 's/backend:3001/127.0.0.1:3001/g' /etc/nginx/mtm-app.conf; \
    for f in /opt/backend/libpcap.so.* /opt/backend/libcap.so.*; do if [ -f "$f" ] && [ ! -e "/usr/lib/${f##*/}" ]; then ln -s "$f" /usr/lib/; fi; done; LD_LIBRARY_PATH=/opt/backend /opt/backend/setcap cap_net_raw+ep /usr/bin/arp-scan; \
    echo "$LOCK_ID" > /etc/mtm-build; bash --version; curl --version; nginx -v
WORKDIR /app
COPY start.sh snapshot.sh /
COPY upstream.lock /etc/mtm-upstream.lock
ENV BACKEND_UPSTREAM=127.0.0.1:3001 NODE_ENV=production PORT=3001 HTTPS_PORT=443 NETFLOW_BIND_PORT=2055
STOPSIGNAL SIGTERM
VOLUME ["/config"]
EXPOSE 443 2055/udp
HEALTHCHECK --interval=15s --timeout=5s --start-period=180s CMD curl -kfSs https://127.0.0.1/api/health >/dev/null || exit 1
ENTRYPOINT ["/sbin/tini","-s","--","/bin/bash","/start.sh"]
CMD []
