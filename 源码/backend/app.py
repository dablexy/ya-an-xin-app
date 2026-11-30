# =============================================================
# 后端入口：跨域、注册各模块蓝图、启动服务
# =============================================================
import os
from flask import Flask, send_from_directory, jsonify

try:
    from flask_cors import CORS
except ImportError:
    # 没装 flask_cors 时也能跑：手机 APP 直连接口，不经过浏览器，无需跨域头
    CORS = None

from auth import auth_bp
from medicines import medicines_bp
from bindings import bindings_bp
from records import records_bp
from health import health_bp

app = Flask(__name__)
if CORS:
    CORS(app)  # 装了 flask_cors 才启用跨域
app.json.ensure_ascii = False  # 返回 JSON 时中文直接显示，不转成 \uXXXX

# 图片保存目录：项目下的 uploads 文件夹，不存在就自动创建
UPLOAD_DIR = os.path.join(os.path.dirname(__file__), "uploads")
os.makedirs(UPLOAD_DIR, exist_ok=True)
app.config["UPLOAD_FOLDER"] = UPLOAD_DIR

# 模块接口统一挂在 /api 前缀下
app.register_blueprint(auth_bp, url_prefix="/api")
app.register_blueprint(medicines_bp, url_prefix="/api")
app.register_blueprint(bindings_bp, url_prefix="/api")
app.register_blueprint(records_bp, url_prefix="/api")
app.register_blueprint(health_bp, url_prefix="/api")


# 把 uploads 目录暴露成可访问的静态地址
@app.route("/uploads/<filename>")
def uploaded_file(filename):
    return send_from_directory(app.config["UPLOAD_FOLDER"], filename)


# 健康检查：部署平台探活用，返回 200 即表示服务在运行
@app.route("/api/health")
def health():
    return jsonify({"code": 0, "msg": "ok", "data": {"status": "up"}})


if __name__ == "__main__":
    # 端口优先取平台注入的 PORT（Render 等），本机调试默认 5000
    port = int(os.environ.get("PORT", 5000))
    # 生产环境关闭 debug；本地需要调试时设环境变量 FLASK_DEBUG=1
    debug = os.environ.get("FLASK_DEBUG", "0") == "1"
    # host=0.0.0.0 允许外部访问；use_reloader=False 避免重载子进程重复启动
    app.run(host="0.0.0.0", port=port, debug=debug, use_reloader=False)
