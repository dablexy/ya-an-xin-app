# =============================================================
# 药品模块：药品列表、新增、修改、删除、药品图片上传
# 字段：数据库蛇形(owner_phone) -> 返回前端驼峰(ownerPhone)
# =============================================================
import os
import uuid
from flask import Blueprint, request, jsonify, current_app

from db import get_conn

medicines_bp = Blueprint("medicines", __name__)

# 允许上传的图片格式
ALLOWED_EXT = {"jpg", "jpeg", "png", "webp"}


# ---------- 统一返回格式 ----------
def _ok(data=None, msg="ok"):
    return jsonify({"code": 0, "msg": msg, "data": data})


def _fail(msg, code=1):
    return jsonify({"code": code, "msg": msg, "data": None})


# 数据库行 -> 前端要用的驼峰字段
def _row_to_med(row):
    return {
        "id": str(row["id"]),
        "name": row["name"],
        "spec": row["spec"] or "",
        "dosage": row["dosage"] or "",
        "mealRelation": row["meal_relation"] or "",
        "timeTag": row["time_tag"] or "",
        "time": row["time"] or "",
        "description": row["description"] or "",
        "imagePath": row["image_path"],
        "ownerPhone": row["owner_phone"],
    }


# ---------- 药品列表：GET /api/medicines?owner=老人手机号 ----------
@medicines_bp.route("/medicines", methods=["GET"])
def list_medicines():
    owner = request.args.get("owner", "").strip()
    conn = get_conn()
    try:
        with conn.cursor() as cur:
            if owner:
                cur.execute(
                    "SELECT * FROM medicines WHERE owner_phone=%s ORDER BY id",
                    (owner,),
                )
            else:
                cur.execute("SELECT * FROM medicines ORDER BY id")
            rows = cur.fetchall()
        return _ok([_row_to_med(r) for r in rows])
    finally:
        conn.close()


# ---------- 新增药品：POST /api/medicines ----------
@medicines_bp.route("/medicines", methods=["POST"])
def add_medicine():
    body = request.get_json(force=True) or {}
    name = (body.get("name") or "").strip()
    owner_phone = (body.get("ownerPhone") or "").strip()

    if not name:
        return _fail("药品名称不能为空")
    if not owner_phone:
        return _fail("缺少所属老人手机号")

    conn = get_conn()
    try:
        with conn.cursor() as cur:
            cur.execute(
                "INSERT INTO medicines "
                "(owner_phone, name, spec, dosage, meal_relation, time_tag, time, description, image_path) "
                "VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s)",
                (
                    owner_phone,
                    name,
                    body.get("spec") or "",
                    body.get("dosage") or "",
                    body.get("mealRelation") or "饭后",
                    body.get("timeTag") or "早餐后",
                    body.get("time") or "",
                    body.get("description") or "",
                    body.get("imagePath"),
                ),
            )
            new_id = cur.lastrowid
        conn.commit()
        return _ok({"id": str(new_id)}, "药品已添加")
    except Exception as e:
        conn.rollback()
        return _fail(f"添加失败: {e}")
    finally:
        conn.close()


# ---------- 修改药品：PUT /api/medicines/{id} ----------
@medicines_bp.route("/medicines/<int:mid>", methods=["PUT"])
def update_medicine(mid):
    body = request.get_json(force=True) or {}
    user_phone = request.headers.get("X-Phone", "")
    conn = get_conn()
    try:
        with conn.cursor() as cur:
            cur.execute("SELECT owner_phone FROM medicines WHERE id=%s", (mid,))
            row = cur.fetchone()
            if row is None:
                return _fail("药品不存在")
            if not _can_operate(cur, row["owner_phone"], user_phone):
                return _fail("无权修改该药品")
            cur.execute(
                "UPDATE medicines SET "
                "name=%s, spec=%s, dosage=%s, meal_relation=%s, time_tag=%s, "
                "time=%s, description=%s, image_path=%s "
                "WHERE id=%s",
                (
                    body.get("name") or "",
                    body.get("spec") or "",
                    body.get("dosage") or "",
                    body.get("mealRelation") or "",
                    body.get("timeTag") or "",
                    body.get("time") or "",
                    body.get("description") or "",
                    body.get("imagePath"),
                    mid,
                ),
            )
        conn.commit()
        return _ok(None, "药品已更新")
    except Exception as e:
        conn.rollback()
        return _fail(f"更新失败: {e}")
    finally:
        conn.close()


# ---------- 删除药品：DELETE /api/medicines/{id} ----------
@medicines_bp.route("/medicines/<int:mid>", methods=["DELETE"])
def delete_medicine(mid):
    user_phone = request.headers.get("X-Phone", "")
    conn = get_conn()
    try:
        with conn.cursor() as cur:
            cur.execute("SELECT owner_phone FROM medicines WHERE id=%s", (mid,))
            row = cur.fetchone()
            if row is None:
                return _fail("药品不存在")
            if not _can_operate(cur, row["owner_phone"], user_phone):
                return _fail("无权删除该药品")
            cur.execute("DELETE FROM medicines WHERE id=%s", (mid,))
        conn.commit()
        return _ok(None, "药品已删除")
    except Exception as e:
        conn.rollback()
        return _fail(f"删除失败: {e}")
    finally:
        conn.close()


# 归属判断：药品归属老人本人，或当前用户是与该老人已绑定的子女
def _can_operate(cur, owner_phone, user_phone):
    if not user_phone:
        return False
    if owner_phone == user_phone:
        return True
    cur.execute(
        "SELECT id FROM bindings "
        "WHERE child_phone=%s AND elder_phone=%s AND status='agreed'",
        (user_phone, owner_phone),
    )
    return cur.fetchone() is not None


# ---------- 图片上传：POST /api/upload ----------
# 返回图片地址 /uploads/文件名，前端把这个地址存到药品的 imagePath
@medicines_bp.route("/upload", methods=["POST"])
def upload_image():
    file = request.files.get("file")
    if file is None or file.filename == "":
        return _fail("没有选择图片")

    # 取扩展名并校验
    ext = file.filename.rsplit(".", 1)[-1].lower() if "." in file.filename else ""
    if ext not in ALLOWED_EXT:
        return _fail("图片格式只支持 jpg / jpeg / png / webp")

    # 用随机文件名，避免重名覆盖
    filename = f"med_{uuid.uuid4().hex}.{ext}"
    save_dir = current_app.config["UPLOAD_FOLDER"]
    file.save(os.path.join(save_dir, filename))

    return _ok({"imageUrl": f"/uploads/{filename}"})
