@echo off
title 药安心 局域网服务器
cd /d "%~dp0..\源码\backend"

rem 优先用本机已装好的 Python（D:\python），没有就退回 PATH 里的 python
if exist "D:\python\python.exe" (set "PY=D:\python\python.exe") else (set "PY=python")

rem ---------- 数据库与端口配置 ----------
rem 密码不写在本脚本里：放在同目录 db_password.txt，文件里只写一行密码
set DB_HOST=127.0.0.1
set DB_PORT=3306
set DB_USER=root
set DB_NAME=ya_an_xin
set PORT=8000

if not exist "%~dp0db_password.txt" (
    echo [提示] 缺少 工具\db_password.txt
    echo        新建这个文件，里面只写一行你的 MySQL 密码，保存即可。
    echo.
    pause
    exit /b 1
)
set /p DB_PASSWORD=<"%~dp0db_password.txt"

"%PY%" print_ip.py
echo.
echo 正在启动服务，本窗口请勿关闭。
echo 手机使用 APP 期间，这个窗口必须一直开着。
echo 关闭本窗口 = 服务器停止，两台手机都会连不上。
echo.
"%PY%" app.py
echo.
echo 服务已退出。若上面有报错，请截图发给助手。
pause
