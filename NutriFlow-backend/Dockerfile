FROM python:3.12-slim-bookworm
# Pinned to Debian 12 (bookworm), not the floating `python:3.12-slim` tag —
# that tag recently moved to Debian 13 (trixie), which renamed
# libgdk-pixbuf2.0-0 to libgdk-pixbuf-2.0-0 and broke this build. Pinning
# avoids chasing renamed packages again on the next Debian bump.

# WeasyPrint needs Pango (with HarfBuzz and Fontconfig) at the OS level —
# these aren't pip-installable. libharfbuzz-subset0 does the font
# subsetting (WeasyPrint 70 falls back to fontTools without it, slower,
# and warns that a future version will require it).
# See https://doc.courtbouillon.org/weasyprint/stable/first_steps.html#linux
RUN apt-get update && apt-get install -y --no-install-recommends \
    libpango-1.0-0 \
    libpangocairo-1.0-0 \
    libpangoft2-1.0-0 \
    libharfbuzz-subset0 \
    libgdk-pixbuf2.0-0 \
    libffi-dev \
    shared-mime-info \
    && rm -rf /var/lib/apt/lists/*

# The service runs as an unprivileged user: a flaw in a request handler or
# in the PDF renderer (which parses user content) does not get root in the
# container. The home directory holds Fontconfig's cache.
RUN groupadd --system --gid 10001 app \
    && useradd --system --uid 10001 --gid app --home-dir /home/app --create-home --shell /usr/sbin/nologin app

WORKDIR /srv

COPY requirements.txt .
# Slow or flaky networks: wait longer for each download and retry it.
ENV PIP_DEFAULT_TIMEOUT=120 PIP_RETRIES=10
RUN pip install --no-cache-dir -r requirements.txt

# Owned by root and read-only to the service: it cannot rewrite its code.
COPY app ./app

USER app:app
ENV PORT=8000 \
    HOME=/home/app \
    PYTHONDONTWRITEBYTECODE=1
CMD ["sh", "-c", "uvicorn app.main:app --host 0.0.0.0 --port ${PORT}"]
