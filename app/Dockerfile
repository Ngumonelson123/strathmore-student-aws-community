# ---- From Code to Cloud: workshop app image ----
FROM python:3.12-slim

# Version + colour are baked in at build time so that a new image = a visible new release.
ARG APP_VERSION=v1
ARG APP_COLOR=#ff9900
ENV APP_VERSION=${APP_VERSION} \
    APP_COLOR=${APP_COLOR} \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

WORKDIR /app

# Install dependencies first: this layer is cached until requirements.txt changes.
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY app.py .
COPY templates/ templates/
COPY static/ static/

# Never run as root inside a container.
RUN useradd --uid 10001 --no-create-home appuser
USER 10001

EXPOSE 8000
# 2 processes x 4 threads: health checks still get answered while /load burns CPU.
# --keep-alive 0 closes each connection -> the browser hits a different pod on every poll.
CMD ["gunicorn", "--bind", "0.0.0.0:8081", "--workers", "2", "--threads", "4", "--worker-class", "gthread", "--keep-alive", "0", "--access-logfile", "-", "app:app"]
