@echo off
title 安装运行依赖（只需一次）
cd /d "%~dp0..\源码\backend"
if exist "D:\python\python.exe" (set "PY=D:\python\python.exe") else (set "PY=python")
"%PY%" -m pip install -r requirements.txt
echo.
echo 装完按任意键关闭。
pause
