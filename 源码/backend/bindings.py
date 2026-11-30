# =============================================================
# 绑定模块：子女发起绑定、老人同意/拒绝、双方已绑列表（多对多）
# =============================================================
from flask import Blueprint, request, jsonify

from db import get_conn

bindings_bp = Blueprint("bindings", __name__)


# ---------- 统一返回格式 ----------
def _ok(data=None, msg="ok"):
    return jsonify({"code": 0, "msg": msg, "data": data})


def _fail(msg, code=1):
    return jsonify({"code": code, "msg": msg, "data": None})


# 绑定行 -> 前端驼峰字段
def _row_to_bind(row):
    return {
        "id": str(row["id"]),
        "childPhone": row["child_phone"],
        "elderPhone": row["elder_phone"],
        "childName": row["child_name"],
        "status": row["status"],
    }


# 账号行 -> 前端驼峰字段
def _row_to_user(row):
    return {
        "username": row["username"],
        "role": row["role"],
        "realName": row["real_name"],
        "phone": row["phone"],
    }


# ---------- 子女发起绑定：POST /api/bindings/request ----------
@bindings_bp.route("/bindings/request", methods=["POST"])
def request_binding():
    body = request.get_json(force=True) or {}
    child_phone = (body.get("childPhone") or "").strip()
    elder_phone = (body.get("elderPhone") or "").strip()
    child_name = (body.get("childName") or "").strip()

    if len(child_phone) != 11 or len(elder_phone) != 11:
        return _fail("手机号格式不正确")
    if child_phone == elder_phone:
        return _fail("不能绑定自己的账号")

    conn = get_conn()
    try:
        with conn.cursor() as cur:
            # 被绑定的老人必须已注册
            cur.execute("SELECT id FROM users WHERE phone=%s", (elder_phone,))
            if cur.fetchone() is None:
                return _fail("该老人手机号未注册")

            # 同方向已有待同意请求就不重复发
            cur.execute(
                "SELECT id FROM bindings "
                "WHERE child_phone=%s AND elder_phone=%s AND status='pending'",
                (child_phone, elder_phone),
            )
            if cur.fetchone():
                return _ok(None, "绑定请求已发送，等待老人同意")

            cur.execute(
                "INSERT INTO bindings (child_phone, elder_phone, child_name, status) "
                "VALUES (%s, %s, %s, 'pending')",
                (child_phone, elder_phone, child_name),
            )
        conn.commit()
        return _ok(None, "绑定请求已发送，等待老人同意")
    except Exception as e:
        conn.rollback()
        return _fail(f"发送失败: {e}")
    finally:
        conn.close()


# ---------- 老人收到的待同意请求：GET /api/bindings/incoming?elderPhone= ----------
@bindings_bp.route("/bindings/incoming", methods=["GET"])
def incoming():
    elder = request.args.get("elderPhone", "").strip()
    conn = get_conn()
    try:
        with conn.cursor() as cur:
            cur.execute(
                "SELECT * FROM bindings WHERE elder_phone=%s AND status='pending' ORDER BY id DESC",
                (elder,),
            )
            rows = cur.fetchall()
        return _ok([_row_to_bind(r) for r in rows])
    finally:
        conn.close()


# ---------- 老人同意 / 拒绝：PUT /api/bindings/{id}/respond ----------
@bindings_bp.route("/bindings/<int:bid>/respond", methods=["PUT"])
def respond(bid):
    body = request.get_json(force=True) or {}
    agree = bool(body.get("agree", False))
    new_status = "agreed" if agree else "rejected"

    conn = get_conn()
    try:
        with conn.cursor() as cur:
            cur.execute(
                "UPDATE bindings SET status=%s WHERE id=%s AND status='pending'",
                (new_status, bid),
            )
            if cur.rowcount == 0:
                return _fail("请求不存在或已处理")
        conn.commit()
        return _ok(None, "已同意绑定" if agree else "已拒绝")
    except Exception as e:
        conn.rollback()
        return _fail(f"操作失败: {e}")
    finally:
        conn.close()


# ---------- 子女已绑定的老人：GET /api/bindings/elders?childPhone= ----------
@bindings_bp.route("/bindings/elders", methods=["GET"])
def elders():
    child = request.args.get("childPhone", "").strip()
    conn = get_conn()
    try:
        with conn.cursor() as cur:
            cur.execute(
                "SELECT u.* FROM bindings b "
                "JOIN users u ON b.elder_phone = u.phone "
                "WHERE b.child_phone=%s AND b.status='agreed'",
                (child,),
            )
            rows = cur.fetchall()
        return _ok([_row_to_user(r) for r in rows])
    finally:
        conn.close()


# ---------- 老人已绑定的子女：GET /api/bindings/children?elderPhone= ----------
@bindings_bp.route("/bindings/children", methods=["GET"])
def children():
    elder = request.args.get("elderPhone", "").strip()
    conn = get_conn()
    try:
        with conn.cursor() as cur:
            cur.execute(
                "SELECT u.* FROM bindings b "
                "JOIN users u ON b.child_phone = u.phone "
                "WHERE b.elder_phone=%s AND b.status='agreed'",
                (elder,),
            )
            rows = cur.fetchall()
        return _ok([_row_to_user(r) for r in rows])
    finally:
        conn.close()
