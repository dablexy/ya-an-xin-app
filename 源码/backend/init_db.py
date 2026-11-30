# =============================================================
# 数据库初始化脚本
# 作用：在新环境上一键建表；连接参数来自 config.py（可被环境变量覆盖）。
# 用法：python init_db.py
# 说明：
#   - 云端（Aiven 等）：数据库已由平台创建，账号通常没有 CREATE DATABASE
#     权限，脚本会直接连到目标库建表；
#   - 本机：若目标库不存在，脚本回退到先建库再建表。
# =============================================================
import pymysql

from config import DB_CONFIG

DDL_STATEMENTS = [
    """
    CREATE TABLE IF NOT EXISTS users (
        id               BIGINT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '内部编号',
        username         VARCHAR(50)     NOT NULL COMMENT '登录用户名（唯一）',
        password_hash   VARCHAR(255)    NOT NULL COMMENT '加密后的密码',
        role             ENUM('elder', 'child') NOT NULL DEFAULT 'elder' COMMENT '老人端/子女端',
        real_name        VARCHAR(50)     NOT NULL DEFAULT '' COMMENT '称呼',
        phone            VARCHAR(11)     NOT NULL COMMENT '手机号',
        emergency_phone  VARCHAR(11)     NOT NULL DEFAULT '' COMMENT 'SOS 紧急电话',
        avatar_path      VARCHAR(255)     DEFAULT NULL COMMENT '头像地址',
        created_at       DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '注册时间',
        PRIMARY KEY (id),
        UNIQUE KEY uk_username (username),
        UNIQUE KEY uk_phone (phone)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='用户账号表'
    """,
    """
    CREATE TABLE IF NOT EXISTS medicines (
        id             BIGINT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '药品编号',
        owner_phone    VARCHAR(11)     NOT NULL COMMENT '所属老人手机号',
        name           VARCHAR(100)    NOT NULL COMMENT '药品名称',
        spec           VARCHAR(100)    NOT NULL DEFAULT '' COMMENT '规格',
        dosage         VARCHAR(100)    NOT NULL DEFAULT '' COMMENT '一次用量',
        meal_relation  VARCHAR(20)     NOT NULL DEFAULT '饭后' COMMENT '饭前/饭后/空腹',
        time_tag       VARCHAR(20)     NOT NULL DEFAULT '早餐后' COMMENT '时段',
        time           VARCHAR(5)      NOT NULL DEFAULT '' COMMENT '计划时刻 HH:mm',
        description    TEXT            COMMENT '注意事项/说明',
        image_path     VARCHAR(255)    DEFAULT NULL COMMENT '图片地址',
        created_at     DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '录入时间',
        PRIMARY KEY (id),
        KEY idx_owner_phone (owner_phone)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='药品表'
    """,
    """
    CREATE TABLE IF NOT EXISTS bindings (
        id           BIGINT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '绑定记录编号',
        child_phone  VARCHAR(11)     NOT NULL COMMENT '子女手机号',
        elder_phone  VARCHAR(11)     NOT NULL COMMENT '老人手机号',
        child_name   VARCHAR(50)     NOT NULL DEFAULT '' COMMENT '子女姓名',
        status       ENUM('pending', 'agreed', 'rejected') NOT NULL DEFAULT 'pending' COMMENT '状态',
        created_at   DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '发起时间',
        PRIMARY KEY (id),
        UNIQUE KEY uk_pair (child_phone, elder_phone),
        KEY idx_child_phone (child_phone),
        KEY idx_elder_phone (elder_phone)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='绑定关系表'
    """,
    """
    CREATE TABLE IF NOT EXISTS med_records (
        id           BIGINT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '记录编号',
        medicine_id  VARCHAR(64)     NOT NULL COMMENT '对应药品编号',
        owner_phone  VARCHAR(11)     NOT NULL DEFAULT '' COMMENT '所属老人手机号',
        record_date  VARCHAR(10)     NOT NULL COMMENT '日期 yyyy-MM-dd',
        time_tag     VARCHAR(20)     NOT NULL DEFAULT '' COMMENT '服药时段',
        taken        TINYINT(1)      NOT NULL DEFAULT 0 COMMENT '1 已服 / 0 未服',
        taken_at     VARCHAR(5)       NOT NULL DEFAULT '' COMMENT '服用时刻 HH:mm',
        PRIMARY KEY (id),
        KEY idx_med_date (medicine_id, record_date),
        KEY idx_owner_date (owner_phone, record_date)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='服药记录表'
    """,
    """
    CREATE TABLE IF NOT EXISTS health_records (
        id           BIGINT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '记录编号',
        owner_phone  VARCHAR(11)     NOT NULL COMMENT '所属老人手机号',
        record_date  VARCHAR(10)     NOT NULL COMMENT '日期 yyyy-MM-dd',
        record_time  VARCHAR(5)      NOT NULL DEFAULT '' COMMENT '记录时刻 HH:mm',
        systolic     INT             NOT NULL COMMENT '高压',
        diastolic    INT             NOT NULL COMMENT '低压',
        heart_rate   INT             NOT NULL DEFAULT 0 COMMENT '心率，0 未填',
        note         VARCHAR(255)    NOT NULL DEFAULT '' COMMENT '备注',
        created_at   DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '录入时间',
        PRIMARY KEY (id),
        KEY idx_owner_date (owner_phone, record_date)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='健康记录表'
    """,
]


def _create_tables(cur):
    for sql in DDL_STATEMENTS:
        cur.execute(sql)

    # 兼容旧库：med_records 缺少归属列时补上（不影响已有数据）
    cur.execute(
        "SELECT COLUMN_NAME FROM information_schema.COLUMNS "
        "WHERE TABLE_SCHEMA=%s AND TABLE_NAME='med_records' "
        "AND COLUMN_NAME='owner_phone'",
        (DB_CONFIG["database"],),
    )
    if cur.fetchone() is None:
        cur.execute(
            "ALTER TABLE med_records "
            "ADD COLUMN owner_phone VARCHAR(11) NOT NULL DEFAULT '' "
            "COMMENT '所属老人手机号' AFTER medicine_id"
        )
        cur.execute(
            "ALTER TABLE med_records ADD KEY idx_owner_date (owner_phone, record_date)"
        )


def _init_existing_db():
    """直连目标库建表（云端场景：库已由平台创建）。"""
    conn = pymysql.connect(**DB_CONFIG, cursorclass=pymysql.cursors.DictCursor)
    try:
        with conn.cursor() as cur:
            _create_tables(cur)
        conn.commit()
    finally:
        conn.close()


def _init_and_create_db():
    """本机回退：目标库不存在时，先建库再建表。"""
    conn = pymysql.connect(
        host=DB_CONFIG["host"],
        port=DB_CONFIG["port"],
        user=DB_CONFIG["user"],
        password=DB_CONFIG["password"],
        charset="utf8mb4",
    )
    try:
        with conn.cursor() as cur:
            cur.execute(
                f"CREATE DATABASE IF NOT EXISTS {DB_CONFIG['database']} "
                "DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci"
            )
            cur.execute(f"USE {DB_CONFIG['database']}")
            _create_tables(cur)
        conn.commit()
    finally:
        conn.close()


if __name__ == "__main__":
    try:
        _init_existing_db()
        print("数据库和 5 张表初始化完成 ✓")
    except Exception as e_existing:
        print(f"直连目标库失败，尝试自动建库: {e_existing}")
        try:
            _init_and_create_db()
            print("已自动建库并完成 5 张表初始化 ✓")
        except Exception as e_create:
            print(f"初始化失败: {e_create}")
