"""帳號刪除流程（THREAT_MODEL §6.3、DB-06；DATA_PRIVACY_SECURITY「帳號刪除」）。

在同一個交易內依序：
1. 鎖住 users 列（同一使用者的其他寫入要等刪除完成）。
2. 撤回所有有效同意（withdrawn_at = now()）。
3. 刪除該使用者的拍攝 session（連帶 session_participants、photo_records、photo_evaluations）
   與 recommendations：這些表對 users 是 SET NULL，不先刪會留下無主資料（DB-06）。
4. 刪除 users 列：favorites、user_preferences、subscriptions 隨外鍵 CASCADE 刪除；
   consent_records 的 user_id 設為 NULL，只留以 subject_ref 對應的假名化紀錄（§9 Q2 待決定）；
   ai_usage_logs 的 user_id 設為 NULL（保存方式待法務決定，§7）。

照片物件儲存尚未建置，沒有 bucket 物件要刪；建置時要在第 3 步之前刪除物件（OBJ-04）。
"""

from sqlalchemy import delete, select
from sqlalchemy.orm import Session

from app import consents
from app.db.models import CaptureSession, Recommendation, User


def delete_account(db: Session, user: User) -> None:
    db.execute(select(User.id).where(User.id == user.id).with_for_update())
    consents.withdraw_all(db, user)
    db.execute(delete(Recommendation).where(Recommendation.user_id == user.id))
    db.execute(delete(CaptureSession).where(CaptureSession.user_id == user.id))
    db.execute(delete(User).where(User.id == user.id))
    db.commit()
