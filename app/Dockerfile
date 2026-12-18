# Pinned, non-root-capable base (listens on 8080 natively, runs as uid 101)
FROM nginxinc/nginx-unprivileged:1.27-alpine

ARG BUILD_SHA=dev
LABEL org.opencontainers.image.title="devops-intern-final" \
      org.opencontainers.image.revision="${BUILD_SHA}"

COPY nginx.conf  /etc/nginx/nginx.conf
COPY index.html  /usr/share/nginx/html/index.html

# Inject the build identifier into the page and the X-Build-SHA header
USER root
RUN awk -v sha="${BUILD_SHA}" '{gsub(/__BUILD_SHA__/, sha); print}' /usr/share/nginx/html/index.html > /tmp/index.html.tmp \
    && mv /tmp/index.html.tmp /usr/share/nginx/html/index.html \
    && awk -v sha="${BUILD_SHA}" '{gsub(/__BUILD_SHA__/, sha); print}' /etc/nginx/nginx.conf > /tmp/nginx.conf.tmp \
    && mv /tmp/nginx.conf.tmp /etc/nginx/nginx.conf
USER 101

EXPOSE 8080

HEALTHCHECK --interval=15s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -q -O /dev/null http://127.0.0.1:8080/healthz || exit 1

CMD ["nginx", "-g", "daemon off;"]