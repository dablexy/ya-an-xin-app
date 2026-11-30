# =============================================================
# 服药记录模块：某天记录、标记已服、近 N 天服药依从性统计
# =============================================================
from datetime import datetime, timedelta

from flask import Blueprint, request, jsonify

from db import get_conn

records_bp = Blueprint("records", __name__)


# ---------- 统一返回格式 ----------
def _ok(data=None, msg="ok"):
    return jsonify({"code": 0, "msg": msg, "data": data})


def _fail(msg, code=1):
    return jsonify({"code": code, "msg": msg, "data": None})


# 记录行 -> 前端驼峰字段
def _row_to_record(row):
    return {
        "medicineId": str(row["medicine_id"]),
        "ownerPhone": row["owner_phone"] or "",
        "date": row["record_date"],
        "timeTag": row["time_tag"],
        "taken": bool(row["taken"]),
        "takenAt": row["taken_at"] or "",
    }


# ---------- 某天服药记录：GET /api/records?date=yyyy-MM-dd&owner=手机号 ----------
@records_bp.route("/records", methods=["GET"])
def list_records():
    date = request.args.get("date", "").strip()
    owner = request.args.get("owner", "").strip() or request.headers.get("X-Phone", "")
    conn = get_conn()
    try:
        with conn.cursor() as cur:
            if owner:
                cur.execute(
                    "SELECT * FROM med_records WHERE record_date=%s AND owner_phone=%s ORDER BY id",
                    (date, owner),
                )
            else:
                cur.execute(
                    "SELECT * FROM med_records WHERE record_date=%s ORDER BY id",
                    (date,),
                )
            rows = cur.fetchall()
        return _ok([_row_to_record(r) for r in rows])
    finally:
        conn.close()


# ---------- 标记已服：POST /api/records/take ----------
@records_bp.route("/records/take", methods=["POST"])
def take():
    body = request.get_json(force=True) or {}
    medicine_id = str(body.get("medicineId") or "").strip()
    owner_phone = (body.get("ownerPhone") or "").strip()
    date = (body.get("date") or "").strip()
    time_tag = body.get("timeTag") or ""

    if not medicine_id or not date:
        return _fail("缺少药品编号或日期")

    now_time = datetime.now().strftime("%H:%M")
    conn = get_conn()
    try:
        with conn.cursor() as cur:
            # 未带归属手机号时，回查药品所属老人
            if not owner_phone:
                cur.execute(
                    "SELECT owner_phone FROM medicines WHERE id=%s",
                    (medicine_id,),
                )
                med = cur.fetchone()
                owner_phone = med["owner_phone"] if med else ""

            # 当天该药已有记录就更新，否则新插入
            cur.execute(
                "SELECT id FROM med_records WHERE medicine_id=%s AND record_date=%s",
                (medicine_id, date),
            )
            exist = cur.fetchone()
            if exist:
                cur.execute(
                    "UPDATE med_records SET taken=1, taken_at=%s, time_tag=%s, owner_phone=%s "
                    "WHERE medicine_id=%s AND record_date=%s",
                    (now_time, time_tag, owner_phone, medicine_id, date),
                )
            else:
                cur.execute(
                    "INSERT INTO med_records "
                    "(medicine_id, owner_phone, record_date, time_tag, taken, taken_at) "
                    "VALUES (%s, %s, %s, %s, 1, %s)",
                    (medicine_id, owner_phone, date, time_tag, now_time),
                )
        conn.commit()
        return _ok(None, "已记录服用")
    except Exception as e:
        conn.rollback()
        return _fail(f"记录失败: {e}")
    finally:
        conn.close()


# ---------- 近 N 天依从性：GET /api/records/adherence?owner=手机号&days=7 ----------
@records_bp.route("/records/adherence", methods=["GET"])
def adherence():
    owner = request.args.get("owner", "").strip()
    try:
        days = int(request.args.get("days", "7"))
    except (TypeError, ValueError):
        days = 7
    days = max(1, min(days, 30))

    conn = get_conn()
    try:
        with conn.cursor() as cur:
            # 该老人药品总数
            cur.execute(
                "SELECT COUNT(*) AS cnt FROM medicines WHERE owner_phone=%s",
                (owner,),
            )
            total = cur.fetchone()["cnt"]

            result = []
            today = datetime.now().date()
            for i in range(days - 1, -1, -1):
                date_str = (today - timedelta(days=i)).strftime("%Y-%m-%d")
                # 当天已服数量：记录关联到该老人的药品
                cur.execute(
                    "SELECT COUNT(*) AS cnt FROM med_records mr "
                    "JOIN medicines m ON mr.medicine_id = CAST(m.id AS CHAR) "
                    "WHERE m.owner_phone=%s AND mr.record_date=%s AND mr.taken=1",
                    (owner, date_str),
                )
                taken = cur.fetchone()["cnt"]
                result.append({"date": date_str, "taken": taken, "total": total})
        return _ok(result)
    finally:
        conn.close()
