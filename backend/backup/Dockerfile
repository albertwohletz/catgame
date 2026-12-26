FROM python:3.12-slim

RUN apt-get update && apt-get install -y --no-install-recommends \
    postgresql-client \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /backup

RUN pip install --no-cache-dir \
    "psycopg[binary]>=3.2.0,<4.0.0" \
    "pyarrow>=17.0.0,<20.0.0" \
    "google-cloud-storage>=2.18.0,<4.0.0"

COPY run_backup.py ./
CMD ["python", "run_backup.py"]
