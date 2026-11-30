# =============================================================
# 账号模块：注册、账号密码登录、短信验证码登录、查看/修改资料
# =============================================================
import random
import time
from flask import Blueprint, request, jsonify

from db import get_conn
from pwd import hash_password, verify_password

auth_bp = Blueprint("auth", __name__)

# 验证码临时存在内存里：手机号 -> (验证码, 生成时间戳)
# 重启服务后失效；部署时可改为 Redis 或数据库存储
_sms_codes = {}
CODE_TTL = 5 * 60  # 验证码 5 分钟有效（秒）


# ---------- 统一返回格式 ----------
def _ok(data=None, msg="ok"):
    return jsonify({"code": 0, "msg": msg, "data": data})


def _fail(msg, code=1):
    return jsonify({"code": code, "msg": msg, "data": None})


# 数据库行 -> 前端要用的驼峰字段
def _row_to_user(row):
    if row is None:
        return None
    return {
        "username": row["username"],
        "role": row["role"],
        "realName": row["real_name"],
        "phone": row["phone"],
        "emergencyPhone": row.get("emergency_phone", ""),
    }


# ---------- 注册：POST /api/auth/register ----------
@auth_bp.route("/auth/register", methods=["POST"])
def register():
    body = request.get_json(force=True) or {}
    username = (body.get("username") or "").strip()
    password = (body.get("password") or "").strip()
    role = body.get("role") or "elder"
    real_name = (body.get("realName") or "").strip()
    phone = (body.get("phone") or "").strip()

    # 后端兜底校验（前端已经校验过一遍）
    if len(username) < 3:
        return _fail("用户名至少 3 位")
    if len(password) < 6:
        return _fail("密码至少 6 位")
    if len(phone) != 11 or not phone.startswith("1"):
        return _fail("手机号格式不正确")
    if role not in ("elder", "child"):
        return _fail("身份只能是 elder 或 child")

    conn = get_conn()
    try:
        with conn.cursor() as cur:
            # 用户名唯一检查
            cur.execute("SELECT id FROM users WHERE username=%s", (username,))
            if cur.fetchone():
                return _fail("用户名已存在")
            # 手机号唯一检查
            cur.execute("SELECT id FROM users WHERE phone=%s", (phone,))
            if cur.fetchone():
                return _fail("该手机号已注册")

            # 密码加密后再入库，绝不存明文
            pwd_hash = hash_password(password)

            cur.execute(
                "INSERT INTO users (username, password_hash, role, real_name, phone) "
                "VALUES (%s, %s, %s, %s, %s)",
                (username, pwd_hash, role, real_name, phone),
            )
        conn.commit()
        return _ok(None, "注册成功")
    except Exception as e:
        conn.rollback()
        return _fail(f"注册失败: {e}")
    finally:
        conn.close()


# ---------- 账号密码登录：POST /api/auth/login ----------
@auth_bp.route("/auth/login", methods=["POST"])
def login():
    body = request.get_json(force=True) or {}
    username = (body.get("username") or "").strip()
    password = (body.get("password") or "").strip()

    conn = get_conn()
    try:
        with conn.cursor() as cur:
            cur.execute("SELECT * FROM users WHERE username=%s", (username,))
            row = cur.fetchone()
            if row is None:
                return _fail("账号或密码错误")
            # 比对加密后的密码
            if not verify_password(password, row["password_hash"]):
                return _fail("账号或密码错误")
        return _ok(_row_to_user(row), "登录成功")
    finally:
        conn.close()


# ---------- 发送验证码：POST /api/auth/sms-code ----------
# 验证码记录到后端控制台，未接入短信服务商
@auth_bp.route("/auth/sms-code", methods=["POST"])
def sms_code():
    body = request.get_json(force=True) or {}
    phone = (body.get("phone") or "").strip()
    if len(phone) != 11:
        return _fail("手机号格式不正确")

    code = f"{random.randint(0, 999999):06d}"  # 6 位数字验证码
    _sms_codes[phone] = (code, time.time())
    # 生产环境可接入短信服务商把码发到手机；当前打印到后端控制台
    print(f"[短信验证码] {phone} -> {code}")
    return _ok(None, "验证码已发送")


# ---------- 手机号 + 验证码登录：POST /api/auth/login-by-code ----------
@auth_bp.route("/auth/login-by-code", methods=["POST"])
def login_by_code():
    body = request.get_json(force=True) or {}
    phone = (body.get("phone") or "").strip()
    code = (body.get("code") or "").strip()

    saved = _sms_codes.get(phone)
    if not saved:
        return _fail("请先获取验证码")
    saved_code, ts = saved
    if time.time() - ts > CODE_TTL:
        return _fail("验证码已过期，请重新获取")
    if saved_code != code:
        return _fail("验证码不正确")

    conn = get_conn()
    try:
        with conn.cursor() as cur:
            cur.execute("SELECT * FROM users WHERE phone=%s", (phone,))
            row = cur.fetchone()
            if row is None:
                return _fail("该手机号未注册")
        return _ok(_row_to_user(row), "登录成功")
    finally:
        conn.close()


# ---------- 查看当前账号资料：GET /api/auth/profile ----------
@auth_bp.route("/auth/profile", methods=["GET"])
def get_profile():
    # 用请求头 X-Phone 标识当前登录用户
    phone = request.headers.get("X-Phone", "")
    conn = get_conn()
    try:
        with conn.cursor() as cur:
            cur.execute("SELECT * FROM users WHERE phone=%s", (phone,))
            row = cur.fetchone()
        if row is None:
            return _fail("账号不存在")
        return _ok(_row_to_user(row))
    finally:
        conn.close()


# ---------- 修改资料（称呼 / 紧急电话）：PUT /api/auth/profile ----------
@auth_bp.route("/auth/profile", methods=["PUT"])
def update_profile():
    phone = request.headers.get("X-Phone", "")
    body = request.get_json(force=True) or {}
    real_name = (body.get("realName") or "").strip()
    emergency = (body.get("emergencyPhone") or "").strip()

    if not phone:
        return _fail("缺少登录手机号")
    if emergency and (len(emergency) != 11 or not emergency.startswith("1")):
        return _fail("紧急联系人手机号格式不正确")

    sets, vals = [], []
    if real_name:
        sets.append("real_name=%s")
        vals.append(real_name)
    if "emergencyPhone" in body:
        sets.append("emergency_phone=%s")
        vals.append(emergency)
    if not sets:
        return _ok(None, "资料未变更")

    conn = get_conn()
    try:
        with conn.cursor() as cur:
            vals.append(phone)
            cur.execute(
                f"UPDATE users SET {', '.join(sets)} WHERE phone=%s",
                vals,
            )
        conn.commit()
        return _ok(None, "资料已更新")
    except Exception as e:
        conn.rollback()
        return _fail(f"更新失败: {e}")
    finally:
        conn.close()
