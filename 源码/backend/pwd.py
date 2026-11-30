# =============================================================
# 密码加密工具
# 装了 bcrypt 就用 bcrypt；没装就退回 Python 自带的 pbkdf2_sha256，
# 这样只装 flask + pymysql 也能直接跑起来。
# =============================================================
import base64
import hashlib
import hmac
import os

try:
    import bcrypt
except ImportError:
    bcrypt = None

_ITERATIONS = 120000


def hash_password(password: str) -> str:
    """把明文密码变成可入库的哈希串"""
    if bcrypt is not None:
        return bcrypt.hashpw(password.encode("utf-8"), bcrypt.gensalt()).decode("utf-8")

    salt = os.urandom(16)
    dk = hashlib.pbkdf2_hmac("sha256", password.encode("utf-8"), salt, _ITERATIONS)
    return "pbkdf2_sha256${}${}${}".format(
        _ITERATIONS,
        base64.b64encode(salt).decode("utf-8"),
        base64.b64encode(dk).decode("utf-8"),
    )


def verify_password(password: str, stored: str) -> bool:
    """校验明文密码与库里存的哈希是否匹配"""
    if not stored:
        return False

    # bcrypt 生成的哈希以 $2a$ / $2b$ / $2y$ 开头
    if stored.startswith("$2"):
        if bcrypt is None:
            return False
        try:
            return bcrypt.checkpw(password.encode("utf-8"), stored.encode("utf-8"))
        except Exception:
            return False

    # 本项目自己生成的 pbkdf2 哈希
    if stored.startswith("pbkdf2_sha256$"):
        try:
            _, iterations, salt_b64, hash_b64 = stored.split("$", 3)
            salt = base64.b64decode(salt_b64)
            dk = hashlib.pbkdf2_hmac(
                "sha256", password.encode("utf-8"), salt, int(iterations)
            )
            return hmac.compare_digest(base64.b64encode(dk).decode("utf-8"), hash_b64)
        except Exception:
            return False

    return False
