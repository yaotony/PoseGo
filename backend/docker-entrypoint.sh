#!/bin/sh
# API 容器進入點：先把資料庫升到最新 migration，成功後才啟動 API（CMD）。
# migration 失敗時容器直接結束，不會帶著舊 schema 啟動。
set -eu

echo "docker-entrypoint: alembic upgrade head"
alembic upgrade head

exec "$@"
