@echo off
title 放行 8000 端口（需管理员）
net session >nul 2>&1
if %errorlevel% neq 0 (
    echo.
    echo  需要管理员权限：请在本文件上点右键，选择"以管理员身份运行"。
    echo.
    pause
    exit /b
)
netsh advfirewall firewall delete rule name="药安心服务器8000" >nul 2>&1
netsh advfirewall firewall add rule name="药安心服务器8000" dir=in action=allow protocol=TCP localport=8000 profile=private,domain,public
if %errorlevel% equ 0 (
    echo  已放行 8000 端口，手机现在可以连进来了。
) else (
    echo  放行失败，请把上面的报错截图发给助手。
)
pause
