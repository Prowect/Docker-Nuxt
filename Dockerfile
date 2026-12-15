FROM node:26.15.0-alpine3.24@sha256:5ad993aa6dbdfde1ee44f2e9d3cfba127e9985815965d4269b7ade77b54a8392

LABEL org.opencontainers.image.title="Docker Nuxt by Prowect"
LABEL org.opencontainers.image.description="Docker image for Nuxt 4 applications"
LABEL org.opencontainers.image.authors="office@prowect.com"
LABEL org.opencontainers.image.source="https://github.com/Prowect/Docker-Nuxt"

ARG NPM_VERSION=11.21.3
# npm requires tar's 7.x stream API.
ARG NPM_TAR_VERSION=7.5.24

RUN set -eux; \
    apk upgrade --no-cache; \
    npm install --global --ignore-scripts --no-audit --no-fund \
        npm@${NPM_VERSION} tar@${NPM_TAR_VERSION}; \
    npm_root=$(npm root -g); \
    rm -rf "$npm_root/npm/node_modules/tar"; \
    mv "$npm_root/tar" "$npm_root/npm/node_modules/tar"; \
    npm cache clean --force

WORKDIR /app

ENV NPM_CONFIG_LOGLEVEL=warn
ENV HOST=0.0.0.0

COPY entrypoint.sh /main-entrypoint.sh
RUN chmod +x /main-entrypoint.sh

EXPOSE 3000

ENTRYPOINT ["/main-entrypoint.sh"]
