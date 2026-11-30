# =============================================================
# 数据库连接配置
# 说明：连接参数优先从环境变量读取（云端部署时在平台后台配置）；
#       未配置环境变量时回退到本机默认值，方便本地直接运行。
#       代码里不写死云端密码，整体复制到别的电脑后路径不用改。
# =============================================================
import os


def _env_int(name: str, default: int) -> int:
    value = os.environ.get(name)
    try:
        return int(value) if value else default
    except ValueError:
        return default


DB_CONFIG = {
    # 云端用环境变量 DB_HOST 等覆盖；本机默认 127.0.0.1
    "host": os.environ.get("DB_HOST", "127.0.0.1"),
    "port": _env_int("DB_PORT", 3306),
    "user": os.environ.get("DB_USER", "root"),
    # 密码不写死在代码里：本机运行前设置环境变量 DB_PASSWORD，云端在平台后台配置
    "password": os.environ.get("DB_PASSWORD", ""),
    "database": os.environ.get("DB_NAME", "ya_an_xin"),
    "charset": "utf8mb4",
}
