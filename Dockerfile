# syntax=docker/dockerfile:1

# Stage 1: Build PostgreSQL from repository source
FROM alpine:3.21 AS builder

RUN apk add --no-cache \
      build-base \
      bison \
      flex \
      perl \
      pkgconf \
      icu-dev \
      openssl-dev \
      readline-dev \
      zlib-dev \
      lz4-dev \
      zstd-dev \
      libxml2-dev \
      util-linux-dev \
      linux-headers

WORKDIR /usr/src/postgresql

COPY . .

RUN ./configure \
      --prefix=/usr/local/pgsql \
      --with-openssl \
      --with-icu \
      --with-lz4 \
      --with-zstd \
      --with-libxml \
      --with-uuid=e2fs \
    && make -j"$(nproc)" world-bin \
    && make install-world-bin

# Stage 2: Minimal non-root runtime image
FROM alpine:3.21 AS runner

ARG GIT_HASH=""
ENV GIT_HASH=${GIT_HASH} \
    PATH="/usr/local/pgsql/bin:${PATH}" \
    PGDATA="/var/lib/postgresql/data"

LABEL org.opencontainers.image.title="postgres" \
      org.opencontainers.image.revision="${GIT_HASH}"

RUN apk add --no-cache \
      dumb-init \
      icu-libs \
      icu-data-full \
      libssl3 \
      libcrypto3 \
      readline \
      zlib \
      lz4-libs \
      zstd-libs \
      libxml2 \
      libuuid \
      tzdata \
    && addgroup -g 1001 -S postgres \
    && adduser -u 1001 -S -G postgres -h /var/lib/postgresql -s /bin/sh postgres \
    && mkdir -p /var/lib/postgresql/data /var/run/postgresql /docker-entrypoint-initdb.d \
    && chown -R postgres:postgres /var/lib/postgresql /var/run/postgresql /docker-entrypoint-initdb.d \
    && chmod 700 /var/lib/postgresql/data

COPY --from=builder --chown=postgres:postgres /usr/local/pgsql /usr/local/pgsql
COPY --chmod=755 docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh

USER postgres

VOLUME ["/var/lib/postgresql/data"]

EXPOSE 5432

HEALTHCHECK --interval=30s --timeout=3s --start-period=15s --retries=3 \
  CMD pg_isready -U "${POSTGRES_USER:-postgres}" -d "${POSTGRES_DB:-postgres}" || exit 1

ENTRYPOINT ["dumb-init", "--", "docker-entrypoint.sh"]
CMD ["postgres"]
