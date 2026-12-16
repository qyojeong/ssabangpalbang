FROM pgvector/pgvector:0.8.5-pg17-trixie

# The base image pins an older PostgreSQL 17 minor, but apt installs the newest PostGIS, which needs symbols of the
# matching server (2026-12: postgis-3.so "undefined symbol: heap_datum_check" on 17.10). Upgrade them together.
RUN apt-get update \
    && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        -o Dpkg::Options::=--force-confold \
        postgresql-17 \
        postgresql-client-17 \
        postgresql-17-postgis-3 \
    && grep -q heap_datum_check /usr/lib/postgresql/17/bin/postgres \
    && rm -rf /var/lib/apt/lists/*
