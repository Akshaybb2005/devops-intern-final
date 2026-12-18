# Pinned, non-root-capable base (listens on 8080 natively, runs as uid 101)
FROM nginxinc/nginx-unprivileged:1.27-alpine

ARG BUILD_SHA=dev
LABEL org.opencontainers.image.title="devops-intern-final" \
      org.opencontainers.image.revision="${BUILD_SHA}"

COPY nginx.conf  /etc/nginx/nginx.conf
COPY index.html  /usr/share/nginx/html/index.html

# Inject the build identifier into the page and the X-Build-SHA header
USER root
RUN escaped_sha=$(printf '%s' "${BUILD_SHA}" | sed 's/[&/\]/\\&/g') \
    && sed -i "s/__BUILD_SHA__/${escaped_sha}/g" /usr/share/nginx/html/index.html /etc/nginx/nginx.conf
USER 101

EXPOSE 8080

HEALTHCHECK --interval=15s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -q -O /dev/null http://127.0.0.1:8080/healthz || exit 1

CMD ["nginx", "-g", "daemon off;"]