#!/usr/bin/env bash
# Workflow: an agent runs a Postgres-backed test suite: part of Django's own tests, against a
# local PostgreSQL 17 with its default settings (fsync and synchronous_commit on), 4 processes.
# Control: the same tests against SQLite in memory, which takes the disk out.
# Untimed setup: identical PostgreSQL binaries (zonky embedded-postgres, the same tarball on
# both sides), initdb, a Python venv with Django 5.2.20 and psycopg.
# Usage: django-postgres.sh <label>
source "$(dirname "$0")/common.sh"
label="$1"; RESULTS="$OUT/django-postgres-$label.txt"; : > "$RESULTS"
PG_VER=17.12.0
DJANGO_TAG=5.2.20
APPS="basic queries aggregation expressions model_fields migrations transactions bulk_create update delete prefetch_related select_related many_to_one many_to_many lookup ordering"
PORT=5433

pg="$W/pg"
if [ ! -x "$pg/bin/postgres" ]; then
  mkdir -p "$pg" && cd "$W" &&
  curl -fsSL -o pg.jar "https://repo1.maven.org/maven2/io/zonky/test/postgres/embedded-postgres-binaries-linux-amd64/$PG_VER/embedded-postgres-binaries-linux-amd64-$PG_VER.jar" &&
  python3 -c "import zipfile,sys; z=zipfile.ZipFile('pg.jar'); n=[x for x in z.namelist() if x.endswith('.txz')][0]; open('pg.txz','wb').write(z.read(n))" &&
  tar -xJf pg.txz -C "$pg" && rm -f pg.jar pg.txz
fi
if [ ! -d "$W/django" ]; then
  git clone -q --depth 1 --branch "$DJANGO_TAG" https://github.com/django/django "$W/django"
  python3 -m venv "$W/venv" && "$W/venv/bin/pip" install -q -e "$W/django" "psycopg[binary]==3.2.12"
fi
cat > "$W/django/tests/bench_postgres.py" <<EOF
DATABASES = {
    "default": {"ENGINE": "django.db.backends.postgresql", "NAME": "django", "USER": "postgres", "HOST": "$W", "PORT": $PORT},
    "other": {"ENGINE": "django.db.backends.postgresql", "NAME": "django_other", "USER": "postgres", "HOST": "$W", "PORT": $PORT},
}
SECRET_KEY = "bench"
PASSWORD_HASHERS = ["django.contrib.auth.hashers.MD5PasswordHasher"]
DEFAULT_AUTO_FIELD = "django.db.models.AutoField"
USE_TZ = False
EOF

"$pg/bin/pg_ctl" -D "$W/pgdata" stop -m fast >/dev/null 2>&1
rm -rf "$W/pgdata"
"$pg/bin/initdb" -D "$W/pgdata" -U postgres -A trust >/dev/null
limit_to_medium
"$pg/bin/pg_ctl" -D "$W/pgdata" -o "-p $PORT -k $W -c listen_addresses=''" -l "$W/pg.log" -w start >/dev/null
machine_line | tee -a "$RESULTS"
"$W/venv/bin/python" - "$W" "$PORT" <<'PY' | tee -a "$RESULTS"
import sys, platform, psycopg
with psycopg.connect(host=sys.argv[1], port=sys.argv[2], user="postgres", dbname="postgres") as c:
    s = {k: c.execute(f"show {k}").fetchone()[0] for k in ("server_version", "fsync", "synchronous_commit", "shared_buffers")}
print(" ".join(f"{k}={v}" for k, v in s.items()), "python=" + platform.python_version())
PY

cd "$W/django/tests"
RT=("$W/venv/bin/python" runtests.py --parallel 4 --noinput -v 1)
step tests_postgres "${RT[@]}" --settings=bench_postgres $APPS
step tests_sqlite "${RT[@]}" --settings=test_sqlite $APPS
"$pg/bin/pg_ctl" -D "$W/pgdata" stop -m fast >/dev/null
