# =============================================================
# 数据库连接封装
# 作用：其他模块统一从这里拿连接，不用重复写连接参数。
# =============================================================
import pymysql

from config import DB_CONFIG


def get_conn():
    """打开一个数据库连接，结果行以字典形式返回（按字段名取值）。"""
    return pymysql.connect(
        **DB_CONFIG,
        cursorclass=pymysql.cursors.DictCursor,
    )
