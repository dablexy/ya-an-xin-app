# =============================================================
# 健康记录模块：血压（高压/低压）+ 可选心率的录入与查询
# =============================================================
from datetime import datetime

from flask import Blueprint, request, jsonify

from db import get_conn

health_bp = Blueprint("health", __name__)


# ---------- 统一返回格式 ----------
def _ok(data=None, msg="ok"):
    return jsonify({"code": 0, "msg": msg, "data": data})


def _fail(msg, code=1):
    return jsonify({"code": code, "msg": msg, "data": None})


# 记录行 -> 前端驼峰字段
def _row_to_record(row):
    return {
        "id": str(row["id"]),
        "ownerPhone": row["owner_phone"],
        "date": row["record_date"],
        "time": row["record_time"],
        "systolic": row["systolic"],
        "diastolic": row["diastolic"],
        "heartRate": row["heart_rate"],
        "note": row["note"],
    }


# ---------- 新增健康记录：POST /api/health-records ----------
@health_bp.route("/health-records", methods=["POST"])
def add_record():
    body = request.get_json(force=True) or {}
    owner_phone = (body.get("ownerPhone") or "").strip()
    systolic = body.get("systolic")
    diastolic = body.get("diastolic")
    heart_rate = body.get("heartRate") or 0
    note = (body.get("note") or "").strip()

    if not owner_phone:
        return _fail("缺少所属老人手机号")
    if systolic is None or diastolic is None:
        return _fail("请填写高压和低压")

    # 数值与合理范围校验
    try:
        systolic = int(systolic)
        diastolic = int(diastolic)
    except (TypeError, ValueError):
        return _fail("血压数值不正确")
    if not (60 <= systolic <= 260) or not (30 <= diastolic <= 200):
        return _fail("血压数值超出合理范围")
    if heart_rate:
        try:
            heart_rate = int(heart_rate)
        except (TypeError, ValueError):
            heart_rate = 0
        if not (0 <= heart_rate <= 220):
            return _fail("心率数值不正确")

    today = datetime.now().strftime("%Y-%m-%d")
    now_time = datetime.now().strftime("%H:%M")

    conn = get_conn()
    try:
        with conn.cursor() as cur:
            cur.execute("SELECT id FROM users WHERE phone=%s", (owner_phone,))
            if cur.fetchone() is None:
                return _fail("所属老人未注册")
            cur.execute(
                "INSERT INTO health_records "
                "(owner_phone, record_date, record_time, systolic, diastolic, heart_rate, note) "
                "VALUES (%s, %s, %s, %s, %s, %s, %s)",
                (owner_phone, today, now_time, systolic, diastolic, heart_rate, note),
            )
            new_id = cur.lastrowid
        conn.commit()
        return _ok({"id": str(new_id)}, "健康记录已保存")
    except Exception as e:
        conn.rollback()
        return _fail(f"保存失败: {e}")
    finally:
        conn.close()


# ---------- 健康记录列表：GET /api/health-records?owner=手机号 ----------
@health_bp.route("/health-records", methods=["GET"])
def list_records():
    owner = request.args.get("owner", "").strip()
    conn = get_conn()
    try:
        with conn.cursor() as cur:
            cur.execute(
                "SELECT * FROM health_records WHERE owner_phone=%s "
                "ORDER BY record_date DESC, record_time DESC",
                (owner,),
            )
            rows = cur.fetchall()
        return _ok([_row_to_record(r) for r in rows])
    finally:
        conn.close()
