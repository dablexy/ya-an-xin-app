// =============================================================
// 药安心 · 数据访问层（方案B：连后端版）
// 作用：把 APP 所有"读数据 / 写数据"的操作集中到这一个文件。
//
// 与方案A（本地版）的区别：
//   - 账号、药品、绑定、服药记录、健康记录都通过 HTTP 读写 Flask 后端；
//   - 页面依赖的"同步读取"方法仍从内存缓存取值，页面代码不用改；
//   - 写操作先请求后端，成功后再更新本地内存缓存；
//   - 主题模式等本机偏好保存在本机 SharedPreferences；紧急联系人电话随账号保存在后端。
//
// 接口统一返回：{"code":0,"msg":"ok","data":...} / {"code":1,...}
// =============================================================

import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';

import 'models.dart';
import 'config.dart';

/// 同时段药品分组：一个时段对应一组药品，老人一次看清这顿要吃哪几种。
class MedGroup {
  static const List<String> mealOrder = ['早餐后', '午餐后', '晚餐后', '睡前'];
  final String timeTag;
  final List<Medicine> meds;
  const MedGroup(this.timeTag, this.meds);
}

class ApiService {
  ApiService._();
  static final ApiService instance = ApiService._();

  // ---- 内存缓存：后端数据拉取后放在这里，页面同步读取 ----
  List<Medicine> _medicines = [];
  List<BindingRequest> _bindings = [];
  List<HealthRecord> _healthRecords = [];
  List<AppAccount> _boundElders = [];
  List<AppAccount> _boundChildren = [];
  final Map<String, List<MedRecord>> _recordCache = {};

  /// 当前登录账号
  AppAccount? current;

  /// 主题模式：'system' / 'light' / 'dark' / 'autoTime'（存本机）
  String themeMode = 'autoTime';

  /// 紧急联系人电话（随当前账号保存在后端）
  String emergencyPhone = '';

  // ------------------------- HTTP 基础助手 -------------------------

  /// 请求头：统一 JSON；带上当前登录手机号供后端识别用户。
  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (current?.phone != null) 'X-Phone': current!.phone,
      };

  /// 统一发请求：[method] GET/POST/PUT/DELETE，[path] 以 /api 开头。
  /// 成功返回完整响应 Map；code 非 0 或网络异常时抛异常，由调用方兜底。
  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? query,
  }) async {
    var uri = Uri.parse('$baseUrl$path');
    if (query != null) uri = uri.replace(queryParameters: query);

    http.Response resp;
    switch (method) {
      case 'GET':
        resp = await http.get(uri, headers: _headers);
        break;
      case 'POST':
        resp = await http.post(uri,
            headers: _headers, body: body == null ? null : jsonEncode(body));
        break;
      case 'PUT':
        resp = await http.put(uri,
            headers: _headers, body: body == null ? null : jsonEncode(body));
        break;
      case 'DELETE':
        resp = await http.delete(uri, headers: _headers);
        break;
      default:
        throw Exception('不支持的请求方法：$method');
    }

    final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
    if (decoded['code'] != 0) {
      throw Exception(decoded['msg'] ?? '请求失败');
    }
    return decoded;
  }

  /// 把后端用户列表转成前端账号模型（密码字段本地留空）。
  List<AppAccount> _accountsFromList(List? list) {
    if (list == null) return [];
    return list.map((e) {
      final m = Map<String, dynamic>.from(e);
      return AppAccount(
        username: m['username'] ?? '',
        password: '',
        role: m['role'] ?? 'elder',
        realName: m['realName'] ?? '',
        phone: m['phone'] ?? '',
      );
    }).toList();
  }

  String _todayStr() {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  // ------------------------- 初始化 -------------------------

  /// 启动时调用一次：读取本机偏好；若存有登录手机号，向后端校验并拉取缓存。
  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    themeMode = p.getString('theme_mode') ?? 'autoTime';
    emergencyPhone = '';

    final savedPhone = p.getString('current_phone');
    if (savedPhone == null || savedPhone.isEmpty) return;

    try {
      // 带上手机号请求资料，校验本机登录态是否仍有效
      final r = await http.get(
        Uri.parse('$baseUrl/api/auth/profile'),
        headers: {'X-Phone': savedPhone},
      );
      final decoded = jsonDecode(r.body) as Map<String, dynamic>;
      if (decoded['code'] != 0) {
        await _clearLocalSession();
        return;
      }
      final data = Map<String, dynamic>.from(decoded['data'] ?? {});
      current = AppAccount(
        username: data['username'] ?? '',
        password: '',
        role: data['role'] ?? 'elder',
        realName: data['realName'] ?? '',
        phone: data['phone'] ?? savedPhone,
      );
      emergencyPhone = data['emergencyPhone'] ?? '';
      await _fetchAfterLogin();
    } catch (_) {
      // 后端连不上时不保留登录态，避免页面拿不到数据
      current = null;
      emergencyPhone = '';
      await _clearLocalSession();
    }
  }

  /// 登录成功后批量拉取：药品、健康记录、绑定关系、当天服药记录。
  Future<void> _fetchAfterLogin() async {
    final phone = current?.phone ?? '';
    if (phone.isEmpty) return;

    // 药品列表（后端不带 owner 时返回全部，前端按归属过滤）
    try {
      final r = await _request('GET', '/api/medicines');
      _medicines = (r['data'] as List)
          .map((e) => Medicine.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {}

    // 当前登录人的健康记录
    try {
      final r = await _request('GET', '/api/health-records', query: {'owner': phone});
      _healthRecords = (r['data'] as List)
          .map((e) => HealthRecord.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {}

    // 绑定关系：老人看待同意请求和已绑子女；子女看已绑老人
    if (current!.role == 'elder') {
      try {
        final r = await _request('GET', '/api/bindings/incoming',
            query: {'elderPhone': phone});
        _bindings = (r['data'] as List)
            .map((e) => BindingRequest.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      } catch (_) {}
      try {
        final r = await _request('GET', '/api/bindings/children',
            query: {'elderPhone': phone});
        _boundChildren = _accountsFromList(r['data'] as List?);
      } catch (_) {}
    } else {
      try {
        final r = await _request('GET', '/api/bindings/elders',
            query: {'childPhone': phone});
        _boundElders = _accountsFromList(r['data'] as List?);
      } catch (_) {}
    }

    await loadRecords(_todayStr(), ownerPhone: phone);
  }

  /// 从后端重新拉全部药品列表（跨设备场景：另一台手机新加的药，
  /// 本机不刷新就一直看不到）。
  Future<void> refreshMedicines() async {
    try {
      final r = await _request('GET', '/api/medicines');
      _medicines = (r['data'] as List)
          .map((e) => Medicine.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {}
  }

  /// 清除本机保存的登录手机号。
  Future<void> _clearLocalSession() async {
    final p = await SharedPreferences.getInstance();
    await p.remove('current_phone');
  }

  // ------------------------- 账号认证 -------------------------

  /// 注册新账号。返回错误信息；成功返回 null。
  /// 对应后端接口：POST /api/auth/register
  Future<String?> register({
    required String username,
    required String password,
    required String role,
    required String realName,
    required String phone,
  }) async {
    try {
      await _request('POST', '/api/auth/register', body: {
        'username': username,
        'password': password,
        'role': role,
        'realName': realName,
        'phone': phone,
      });
      return null;
    } catch (e) {
      return e.toString().replaceFirst('Exception: ', '');
    }
  }

  /// 账号密码登录。成功返回账号，失败返回 null。
  /// 对应后端接口：POST /api/auth/login
  Future<AppAccount?> loginByPassword(String username, String password) async {
    try {
      final r = await _request('POST', '/api/auth/login',
          body: {'username': username, 'password': password});
      return _applyLogin(Map<String, dynamic>.from(r['data'] ?? {}));
    } catch (_) {
      return null;
    }
  }

  /// 发送短信验证码。
  /// 对应后端接口：POST /api/auth/sms-code
  /// 验证码由后端生成并记录到后端控制台，接口不回传，这里返回空字符串。
  Future<String> sendSmsCode(String phone) async {
    try {
      await _request('POST', '/api/auth/sms-code', body: {'phone': phone});
    } catch (_) {}
    return '';
  }

  /// 手机号 + 验证码登录。校验通过后返回账号；失败返回 null。
  /// 对应后端接口：POST /api/auth/login-by-code
  Future<AppAccount?> loginByPhoneCode(String phone, String code) async {
    try {
      final r = await _request('POST', '/api/auth/login-by-code',
          body: {'phone': phone, 'code': code});
      return _applyLogin(Map<String, dynamic>.from(r['data'] ?? {}));
    } catch (_) {
      return null;
    }
  }

  /// 登录成功后的统一处理：写当前账号、存本机登录态、拉取缓存。
  Future<AppAccount?> _applyLogin(Map<String, dynamic> data) async {
    current = AppAccount(
      username: data['username'] ?? '',
      password: '',
      role: data['role'] ?? 'elder',
      realName: data['realName'] ?? '',
      phone: data['phone'] ?? '',
    );
    emergencyPhone = data['emergencyPhone'] ?? '';
    final p = await SharedPreferences.getInstance();
    await p.setString('current_phone', current!.phone);
    await _fetchAfterLogin();
    return current;
  }

  /// 按手机号查找账号（绑定时用；HTTP 版从当前缓存匹配）。
  AppAccount? accountByPhone(String phone) {
    if (current?.phone == phone) return current;
    for (final a in _boundElders) {
      if (a.phone == phone) return a;
    }
    for (final a in _boundChildren) {
      if (a.phone == phone) return a;
    }
    return null;
  }

  /// 退出登录，清空当前登录态与本机保存的手机号。
  Future<void> logout() async {
    current = null;
    emergencyPhone = '';
    _medicines = [];
    _bindings = [];
    _healthRecords = [];
    _boundElders = [];
    _boundChildren = [];
    _recordCache.clear();
    await _clearLocalSession();
  }

  // ------------------------- 主题设置（存本机） -------------------------

  Future<void> setThemeMode(String mode) async {
    themeMode = mode;
    final p = await SharedPreferences.getInstance();
    await p.setString('theme_mode', mode);
  }

  // ------------------------- 药品管理 -------------------------

  /// 取某位老人名下的药品；[ownerPhone] 为空时返回全部（读内存缓存）。
  List<Medicine> medicinesFor(String ownerPhone) {
    if (ownerPhone.isEmpty) return List.unmodifiable(_medicines);
    return _medicines.where((m) => m.ownerPhone == ownerPhone).toList();
  }

  Medicine? medicineById(String id) {
    for (final m in _medicines) {
      if (m.id == id) return m;
    }
    return null;
  }

  /// 新增药品。对应后端接口：POST /api/medicines
  Future<void> addMedicine(Medicine med) async {
    final r = await _request('POST', '/api/medicines', body: {
      'ownerPhone': med.ownerPhone,
      'name': med.name,
      'spec': med.spec,
      'dosage': med.dosage,
      'mealRelation': med.mealRelation,
      'timeTag': med.timeTag,
      'time': med.time,
      'description': med.description,
      'imagePath': med.imagePath,
    });
    final newId = (r['data']?['id'] ?? '').toString();
    final saved = Medicine(
      id: newId.isEmpty ? med.id : newId,
      name: med.name,
      spec: med.spec,
      dosage: med.dosage,
      mealRelation: med.mealRelation,
      timeTag: med.timeTag,
      time: med.time,
      description: med.description,
      imagePath: med.imagePath,
      ownerPhone: med.ownerPhone,
    );
    _medicines.add(saved);
  }

  /// 更新药品。对应后端接口：PUT /api/medicines/{id}
  Future<void> updateMedicine(Medicine med) async {
    await _request('PUT', '/api/medicines/${med.id}', body: {
      'name': med.name,
      'spec': med.spec,
      'dosage': med.dosage,
      'mealRelation': med.mealRelation,
      'timeTag': med.timeTag,
      'time': med.time,
      'description': med.description,
      'imagePath': med.imagePath,
    });
    final i = _medicines.indexWhere((m) => m.id == med.id);
    if (i >= 0) _medicines[i] = med;
  }

  /// 删除药品。对应后端接口：DELETE /api/medicines/{id}
  Future<void> deleteMedicine(String id) async {
    await _request('DELETE', '/api/medicines/$id');
    _medicines.removeWhere((m) => m.id == id);
  }

  /// 上传药品图片到后端，返回可访问的完整图片地址。
  /// 对应后端接口：POST /api/upload（FormData 字段 file）
  Future<String?> saveImagePersistent(XFile? xfile) async {
    if (xfile == null) return null;
    final req = http.MultipartRequest('POST', Uri.parse('$baseUrl/api/upload'));
    req.files.add(await http.MultipartFile.fromPath('file', xfile.path));
    final streamed = await req.send();
    final resp = await http.Response.fromStream(streamed);
    final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
    if (decoded['code'] != 0) return null;
    final rel = (decoded['data']?['imageUrl'] ?? '').toString();
    return resolveImageUrl(rel);
  }

  // ------------------------- 绑定关系（双向同意） -------------------------

  /// 重新从后端拉一次绑定关系（老人端"绑定请求"页打开时调用）。
  /// 跨设备场景下，另一台手机刚发出的申请只有重新请求才能看到——
  /// 只读内存缓存会一直显示"暂无待处理的绑定请求"。
  Future<void> refreshBindings() async {
    final me = current;
    final phone = me?.phone ?? '';
    if (me == null || phone.isEmpty) return;
    if (me.role == 'elder') {
      try {
        final r = await _request('GET', '/api/bindings/incoming',
            query: {'elderPhone': phone});
        _bindings = (r['data'] as List)
            .map((e) => BindingRequest.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      } catch (_) {}
      try {
        final r = await _request('GET', '/api/bindings/children',
            query: {'elderPhone': phone});
        _boundChildren = _accountsFromList(r['data'] as List?);
      } catch (_) {}
    } else {
      try {
        final r = await _request('GET', '/api/bindings/elders',
            query: {'childPhone': phone});
        _boundElders = _accountsFromList(r['data'] as List?);
      } catch (_) {}
    }
  }

  /// 子女发起绑定。对应后端接口：POST /api/bindings/request
  Future<void> sendBindingRequest({
    required String childPhone,
    required String elderPhone,
    required String childName,
  }) async {
    await _request('POST', '/api/bindings/request', body: {
      'childPhone': childPhone,
      'elderPhone': elderPhone,
      'childName': childName,
    });
    // 本地缓存补一条待同意请求，老人端刷新即可看到
    _bindings.add(BindingRequest(
      childPhone: childPhone,
      elderPhone: elderPhone,
      childName: childName,
      status: 'pending',
    ));
  }

  /// 老人端收到的待同意绑定请求（读内存缓存）。
  List<BindingRequest> pendingForElder(String elderPhone) {
    return _bindings
        .where((b) => b.elderPhone == elderPhone && b.status == 'pending')
        .toList();
  }

  /// 老人对绑定请求作出同意 / 拒绝。
  /// 对应后端接口：PUT /api/bindings/{id}/respond
  Future<void> respondBinding(
      String childPhone, String elderPhone, bool agree) async {
    BindingRequest? find() {
      for (final b in _bindings) {
        if (b.childPhone == childPhone &&
            b.elderPhone == elderPhone &&
            b.status == 'pending') {
          return b;
        }
      }
      return null;
    }

    var target = find();
    // 本地缓存里没有（APP 重启过、或请求是刚在另一台手机上发的）就先从后端拉一次
    if (target == null) {
      await refreshBindings();
      target = find();
    }
    if (target == null || target.id.isEmpty) return;

    await _request('PUT', '/api/bindings/${target.id}/respond',
        body: {'agree': agree});
    target.status = agree ? 'agreed' : 'rejected';

    // 同意后立刻刷新，让老人端的"联系家人"马上能看到这位子女
    await refreshBindings();
  }

  /// 子女已绑定的老人账号列表（读内存缓存）。
  List<AppAccount> boundEldersForChild(String childPhone) =>
      List.unmodifiable(_boundElders);

  /// 老人已绑定的子女账号列表（读内存缓存）。
  List<AppAccount> boundChildrenForElder(String elderPhone) =>
      List.unmodifiable(_boundChildren);

  // ------------------------- 服药记录 -------------------------

  /// 取某天的全部服药记录（读内存缓存）。日期格式 yyyy-MM-dd。
  List<MedRecord> recordsOfDate(String date) {
    final p = _recordCache[date] ?? [];
    return p;
  }

  /// 取某位老人某天的服药记录（按归属手机号过滤）。
  List<MedRecord> recordsOfOwner(String date, String ownerPhone) {
    final all = _recordCache[date] ?? [];
    if (ownerPhone.isEmpty) return all;
    return all.where((r) => r.ownerPhone == ownerPhone).toList();
  }

  /// 把药品的 HH:mm 时间拼成今天的时刻；时间为空或格式错误返回 null。
  DateTime? scheduledToday(Medicine med, {DateTime? ref}) {
    if (med.time.isEmpty) return null;
    final parts = med.time.split(':');
    if (parts.length != 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null || h > 23 || m > 59) return null;
    final now = ref ?? DateTime.now();
    return DateTime(now.year, now.month, now.day, h, m);
  }

  /// 该药品今天是否已过计划服药时间（用于漏服判断）。
  bool isTimePassed(Medicine med, {DateTime? ref}) {
    final s = scheduledToday(med, ref: ref);
    return s != null && s.isBefore(ref ?? DateTime.now());
  }

  /// 取某位老人名下"今天已到点但还没服"的漏服药品。
  List<Medicine> missedOn(String ownerPhone, String date) {
    return medicinesFor(ownerPhone)
        .where((m) => !isTaken(m.id, date) && isTimePassed(m))
        .toList();
  }

  /// 取今天下一次要服的药（未服里计划时间最近的）；都服完返回 null。
  Medicine? nextUpcoming(String ownerPhone, String date) {
    final now = DateTime.now();
    final pending = medicinesFor(ownerPhone)
        .where((m) => !isTaken(m.id, date))
        .toList();
    if (pending.isEmpty) return null;
    DateTime planOf(Medicine m) =>
        scheduledToday(m) ?? DateTime(now.year, now.month, now.day, 23, 59);
    pending.sort((a, b) => planOf(a).compareTo(planOf(b)));
    return pending.first;
  }

  /// 今天已服药品数量 / 总数。
  (int taken, int total) todayProgress(String ownerPhone, String date) {
    final meds = medicinesFor(ownerPhone);
    final taken = meds.where((m) => isTaken(m.id, date)).length;
    return (taken, meds.length);
  }

  /// 药品按时段归组；返回顺序为 早餐后 → 午餐后 → 晚餐后 → 睡前。
  List<MedGroup> medicinesGrouped(String ownerPhone) {
    final meds = medicinesFor(ownerPhone);
    final result = <MedGroup>[];
    for (final tag in MedGroup.mealOrder) {
      final list = meds.where((m) => m.timeTag == tag).toList();
      if (list.isNotEmpty) result.add(MedGroup(tag, list));
    }
    final known = MedGroup.mealOrder.toSet();
    final rest = meds.where((m) => !known.contains(m.timeTag)).toList();
    if (rest.isNotEmpty) result.add(MedGroup('其他', rest));
    return result;
  }

  /// 近 7 天每天的服药完成情况（趋势页柱状图用）。
  /// 对应后端接口：GET /api/records/adherence?owner=&days=7
  Future<List<AdherenceDay>> adherenceLast7Days(String ownerPhone) async {
    final result = <AdherenceDay>[];
    try {
      final r = await _request('GET', '/api/records/adherence',
          query: {'owner': ownerPhone, 'days': '7'});
      for (final e in (r['data'] as List)) {
        final m = Map<String, dynamic>.from(e);
        result.add(AdherenceDay(
          m['date'] ?? '',
          (m['taken'] ?? 0) as int,
          (m['total'] ?? 0) as int,
        ));
      }
    } catch (_) {
      // 后端异常时退回空结果，页面显示空图表
    }
    return result;
  }

  /// 新增一条健康记录。对应后端接口：POST /api/health-records
  Future<void> addHealthRecord(HealthRecord record) async {
    final r = await _request('POST', '/api/health-records', body: {
      'ownerPhone': record.ownerPhone,
      'systolic': record.systolic,
      'diastolic': record.diastolic,
      'heartRate': record.heartRate,
      'note': record.note,
    });
    final newId = (r['data']?['id'] ?? '').toString();
    final saved = HealthRecord(
      id: newId.isEmpty ? record.id : newId,
      ownerPhone: record.ownerPhone,
      date: record.date,
      time: record.time,
      systolic: record.systolic,
      diastolic: record.diastolic,
      heartRate: record.heartRate,
      note: record.note,
    );
    _healthRecords.add(saved);
  }

  /// 取某位老人的全部健康记录，按日期、时刻倒序（读内存缓存）。
  List<HealthRecord> healthRecordsOf(String ownerPhone) {
    final list =
        _healthRecords.where((h) => h.ownerPhone == ownerPhone).toList();
    list.sort((a, b) {
      final byDate = b.date.compareTo(a.date);
      return byDate != 0 ? byDate : b.time.compareTo(a.time);
    });
    return list;
  }

  /// 读取指定日期记录到内存。对应后端接口：GET /api/records?date=
  Future<void> loadRecords(String date, {String? ownerPhone}) async {
    try {
      final r = await _request('GET', '/api/records',
          query: {'date': date, if (ownerPhone != null && ownerPhone.isNotEmpty) 'owner': ownerPhone});
      _recordCache[date] = (r['data'] as List)
          .map((e) => MedRecord.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      _recordCache[date] = [];
    }
  }

  /// 标记某药在某天已服用。对应后端接口：POST /api/records/take
  Future<void> markTaken(Medicine med, String date) async {
    await _request('POST', '/api/records/take', body: {
      'medicineId': med.id,
      'ownerPhone': med.ownerPhone,
      'date': date,
      'timeTag': med.timeTag,
    });
    await loadRecords(date);
  }

  /// 当天某药是否已服（读内存缓存）。
  bool isTaken(String medicineId, String date) {
    return _recordCache[date]
            ?.any((r) => r.medicineId == medicineId && r.taken) ??
        false;
  }

  /// 保存紧急联系人电话到当前账号。对应后端接口：PUT /api/auth/profile
  Future<void> saveEmergencyPhone(String phone) async {
    if (current == null) return;
    try {
      await _request('PUT', '/api/auth/profile', body: {'emergencyPhone': phone});
      emergencyPhone = phone;
    } catch (_) {}
  }

  /// 更新当前账号称呼。对应后端接口：PUT /api/auth/profile
  Future<void> updateProfile({String? realName, String? phone}) async {
    if (current == null) return;
    try {
      await _request('PUT', '/api/auth/profile', body: {
        if (realName != null && realName.isNotEmpty) 'realName': realName,
      });
      if (realName != null && realName.isNotEmpty) current!.realName = realName;
      if (phone != null && phone.isNotEmpty) current!.phone = phone;
    } catch (_) {}
  }

  /// 保存设备推送 token，供后端远程推送通知使用。
  Future<void> savePushToken(String token) async {
    final p = await SharedPreferences.getInstance();
    await p.setString('push_token', token);
  }
}
