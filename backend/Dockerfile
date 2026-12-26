# 以 digest 固定基底映像（python:3.12-slim）。升級時重新取得 digest：
#   docker buildx imagetools inspect python:3.12-slim
FROM python:3.12-slim@sha256:df5f432ededef71dda688441d1e57f631b2427541ac6cce5cf65da41745d3f76

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1

WORKDIR /app

RUN addgroup --system app && adduser --system --ingroup app app

# requirements.txt 由 uv.lock 匯出（uv export --no-dev --no-emit-project，含 hash），
# 因此映像內的版本與 uv.lock 一致。
COPY requirements.txt .
RUN pip install --no-cache-dir --require-hashes -r requirements.txt

COPY alembic.ini ./
COPY migrations ./migrations
COPY app ./app
COPY --chmod=755 docker-entrypoint.sh ./
USER app

EXPOSE 8000
# 進入點先執行 alembic upgrade head，再 exec CMD。
ENTRYPOINT ["./docker-entrypoint.sh"]
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
