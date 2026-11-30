# 药安心 · 适老化用药提醒 APP（局域网互联版）

面向老年人的用药提醒与家属代管应用：老人一台手机、子女一台手机，连同一个 WiFi 即可互通；
数据全部存在本地电脑的 MySQL，不上云，不装服务器也不用付费。

**技术栈**：Flutter（Dart）客户端 · Flask + MySQL 后端 · bcrypt 密码哈希 · 本地通知提醒

**项目规模**：13 个 Dart 页面与组件、10 个后端接口模块、5 张数据表

---

## 界面预览

<table>
<tr>
<td align="center"><img src="docs/screenshots/elder-home.jpg" width="230"><br>老人端首页：倒计时提醒 + 一键打卡</td>
<td align="center"><img src="docs/screenshots/child-home.jpg" width="230"><br>子女端首页：绑定老人、远程代管用药</td>
</tr>
<tr>
<td align="center"><img src="docs/screenshots/calendar.jpg" width="230"><br>用药日历：哪天吃了、哪天漏了</td>
<td align="center"><img src="docs/screenshots/trend.jpg" width="230"><br>健康趋势：近 7 天依从率与血压</td>
</tr>
</table>

<!-- more-shots -->
更多界面：

<table>
<tr>
<td align="center"><img src="docs/screenshots/add-medicine.jpg" width="230"><br>添加药品：子女端录入名称、剂量、时间</td>
<td align="center"><img src="docs/screenshots/medicine-detail.jpg" width="230"><br>药品详情：用法用量与拍照留档</td>
</tr>
<tr>
<td align="center"><img src="docs/screenshots/bind-request.jpg" width="230"><br>绑定请求：老人确认后子女才能代管</td>
<td align="center"><img src="docs/screenshots/record-bp.jpg" width="230"><br>记录血压：随手记一条，进趋势图</td>
</tr>
</table>


两台手机（老人一台、子女一台）连同一个 WiFi，就能互相看到对方的药品和提醒。
数据全部存在这台电脑上，不上传任何云服务器，永久免费。

---

## 怎么用（电脑 + 两台手机）

### 一、电脑这边（只做一次）

| 步骤 | 操作 |
|---|---|
| 1 | 在 `工具\` 下新建文件 `db_password.txt`，里面只写一行你的 MySQL 密码（保存后不带 BOM 也可以）。**密码不写进任何脚本，所以必须自己建这个文件** |
| 2 | 确认 MySQL 在运行：小皮面板里点"启动 MySQL"（或系统服务里启动 MySQL 服务） |
| 3 | 右键 `工具\允许手机访问-防火墙.bat` → **以管理员身份运行**，给 8000 端口放行（只做一次） |
| 4 | 双击 `工具\启动服务器.bat`，窗口里打印出 `http://10.218.57.245:8000` 就说明起来了，**这个窗口别关** |

> 关掉这个窗口 = 服务器停止，两台手机立刻都连不上。

首次还需要建库建表：在 `源码\backend\` 下执行一次 `python init_db.py`（同样需要设置好 `DB_PASSWORD` 环境变量）。

### 二、手机这边（两台手机各装一次）

| 步骤 | 操作 |
|---|---|
| 5 | 两台手机都安装 `安装包\药安心-局域网互联版.apk`（允许"未知来源"安装）。**仓库里不含 APK**，可以在本地按下方说明自行编译 |
| 6 | 两台手机连**同一个 WiFi**（不能用手机流量） |
| 7 | 打开 APP，登录页最下面点"服务器：…"，地址填 `http://10.218.57.245:8000` |
| 8 | 老人那台注册"我是老人"账号；子女那台注册"我是子女"账号 |
| 9 | 子女端输入老人手机号 → 申请绑定 → 切到老人端点"同意" |
| 10 | 子女端加药，老人那台下拉刷新就能看到；老人打卡，子女那台能看到进度 |

### 三、先测这一步，能少折腾一半

用手机浏览器打开 `http://10.218.57.245:8000/api/health`

| 看到什么 | 说明 |
|---|---|
| `{"code":0,...,"status":"up"}` | 通了 —— APP 还连不上，就是 APP 里地址填错或不在同一 WiFi |
| 打不开 / 一直转圈 | 启动窗口被关了，或防火墙没放行，或手机不在同一个 WiFi |

电脑换了 WiFi，IP 会变：重新双击启动脚本看它打印的新 IP，手机登录页把地址改成新的即可。

### 四、想自己编译 APK

1. 安装 Flutter 3.24.x（Dart 3.5.x）
2. 把 `源码\app_flutter\` 整个**复制到英文路径**（例如 `D:\build\app_flutter`）——放在中文路径下编译会失败
3. 在该目录执行 `flutter pub get`
4. 再执行 `flutter build apk --release`
5. 产物：`build\app\outputs\flutter-apk\app-release.apk`

---

## 目录里都是什么

| 位置 | 是什么 | 怎么用 |
|---|---|---|
| `安装包\药安心-局域网互联版.apk` | 装到两台手机上的安装包（22.2 MB） | 直接安装 |
| `工具\启动服务器.bat` | 启动电脑端服务 | 双击，窗口不要关 |
| `工具\允许手机访问-防火墙.bat` | 放行 8000 端口，让手机能连到电脑 | 右键"以管理员身份运行"一次 |
| `工具\安装依赖-只需一次.bat` | 电脑缺 Python 库时补装 | 正常情况用不到 |
| `源码\app_flutter\` | 手机 APP 的 Flutter 工程 | 改界面/功能时看 |
| `源码\backend\` | 电脑端后端（Python Flask + MySQL） | 改接口/数据时看 |
| `项目说明.md` | 就是本文件：每个文件干什么、APP 有哪些功能 | 先看它 |

> `源码\app_flutter\build\` 和 `源码\app_flutter\.dart_tool\` 是 Flutter 的编译缓存（约 60 MB），不影响使用，想省空间可以整个删掉，下次编译会自动重建。

### `源码\app_flutter\lib` 每个文件

| 文件 | 作用 |
|---|---|
| `main.dart` | 程序入口：启动时读服务器地址、加载数据 |
| `config.dart` | 服务器地址配置（默认 `10.218.57.245:8000`，可在登录页改） |
| `api_service.dart` | 所有与电脑后端的通信（登录、药品、绑定、记录、上传） |
| `models.dart` | 数据模型（用户 / 药品 / 服药记录 / 血压记录） |
| `theme.dart` | 大字体、高对比度的适老化主题（含夜间模式） |
| `notification_service.dart` | 本地用药提醒通知 |
| `pages\login_page.dart` | 登录、注册，以及"服务器地址"设置弹窗 |
| `pages\elder_page.dart` | 老人端首页：药品卡片、倒计时、打卡、刷新 |
| `pages\child_page.dart` | 子女端首页：绑定老人、代管药品、异常提醒 |
| `pages\calendar_page.dart` | 用药日历，点某天看当天服药明细 |
| `pages\health_page.dart` | 血压 / 心率录入 |
| `pages\trend_page.dart` | 近 7 天依从率、血压趋势图 |
| `pages\settings_page.dart` | 设置：称呼、紧急联系人、主题切换 |
| `widgets\med_image.dart` | 药品图片组件（本地图/网络图统一处理） |

### `源码\backend\` 每个文件

| 文件 | 作用 |
|---|---|
| `app.py` | 服务入口：注册所有接口，监听 8000 端口 |
| `config.py` | 数据库配置（全读环境变量，源码里不含密码） |
| `db.py` | 数据库连接工具 |
| `auth.py` | 注册、密码登录、验证码登录、修改资料 |
| `medicines.py` | 药品增删改查、药盒图片上传 |
| `bindings.py` | 老人与子女的绑定申请与同意 |
| `records.py` | 服药打卡、按日查询、依从率统计 |
| `health.py` | 血压心率记录 |
| `pwd.py` | 密码加密（有 bcrypt 就用它，没有就用 Python 自带算法） |
| `print_ip.py` | 启动时自动打印本机 IP，方便填到手机里 |
| `init_db.py` | 首次建库建表（5 张表：users / bindings / medicines / med_records / health_records） |
| `requirements.txt` | Python 依赖清单（只需 flask、pymysql） |

---

## APP 实现了哪些功能

**老人端**

- 大字药品卡片：药名、剂量、服用时间，左右滑动切换
- 下一次吃药的倒计时，到点手机弹通知
- 一键"已服药"打卡，记录自动进日历
- 用药日历：哪天吃了、哪天漏了，一眼看出来
- 血压 / 心率录入，近 7 天趋势图
- 紧急联系：一键拨给子女

**子女端**

- 输入老人手机号发起绑定，老人同意后两端互通
- 远程给老人加药、改药、删药，可拍药盒照片
- 看老人当天服药进度，漏服会提示
- 看老人的血压记录与趋势

**两端共用**

- 账号密码登录 / 手机验证码登录
- 白天黑夜主题，跟随系统自动切换
- 登录页可改服务器地址（换 WiFi、换电脑都不用重装 APP）

---

## 常见问题

| 问题 | 处理 |
|---|---|
| 手机连不上 | ① 电脑和手机连的是同一个 WiFi ② 那个黑色窗口没被关掉 ③ 防火墙脚本以管理员身份跑过一次 |
| 电脑换了 WiFi / IP 变了 | 重新双击启动脚本，窗口会打印新 IP；手机登录页把地址改成新 IP |
| 数据存在哪 | 全部在这台电脑的 MySQL（库名 `ya_an_xin`），手机只负责显示，删 APP 不会丢数据 |
| 提示数据库连不上 | 打开小皮面板/服务，确认 MySQL 正在运行 |
