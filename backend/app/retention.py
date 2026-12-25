"""資料保存期限清除：刪除超過 DATA_RETENTION_DAYS 的拍攝 session。

由排程（cron、Kubernetes CronJob 或平台的排程工作）每天呼叫一次，可重複執行：

    python -m app.retention            # 刪除
    python -m app.retention --dry-run  # 只計數

以 `sessions.started_at` 判斷，帳號已刪除的無主 session 一樣清除。刪除 session 會隨外鍵 CASCADE
刪掉 session_participants、photo_records、photo_evaluations。
保存天數預設 365（暫定，待 owner 決定），見 docs/DATA_PRIVACY_SECURITY.md「資料保存期限」。
"""

import argparse
import sys
from collections.abc import Sequence
from datetime import UTC, datetime, timedelta

from sqlalchemy import delete, func, select
from sqlalchemy.orm import Session

from app.db.models import CaptureSession


def cutoff_for(days: int, now: datetime | None = None) -> datetime:
    return (now or datetime.now(UTC)) - timedelta(days=days)


def purge_expired_sessions(
    db: Session, *, days: int, now: datetime | None = None, dry_run: bool = False
) -> int:
    """刪除 started_at 早於保存期限的 session，回傳筆數（dry_run 時只計數）。"""
    expired = CaptureSession.started_at < cutoff_for(days, now)
    if dry_run:
        return int(db.scalar(select(func.count()).select_from(CaptureSession).where(expired)) or 0)
    deleted = db.execute(delete(CaptureSession).where(expired).returning(CaptureSession.id)).all()
    db.commit()
    return len(deleted)


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        prog="python -m app.retention",
        description="依 DATA_RETENTION_DAYS 刪除超過保存期限的拍攝 session（可重複執行）。",
    )
    parser.add_argument("--dry-run", action="store_true", help="只計算會刪除的筆數，不刪除。")
    args = parser.parse_args(argv)

    from app.db.session import create_db_engine, create_session_factory
    from app.settings import get_settings

    settings = get_settings()
    engine = create_db_engine(settings.database_url)
    try:
        with create_session_factory(engine)() as db:
            count = purge_expired_sessions(
                db, days=settings.data_retention_days, dry_run=args.dry_run
            )
    finally:
        engine.dispose()
    verb = "would delete" if args.dry_run else "deleted"
    print(f"retention_days: {settings.data_retention_days}")
    print(f"sessions {verb}: {count}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
