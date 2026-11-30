// =============================================================
// 药安心 · 数据模型层
// 作用：定义 APP 里用到的四类核心数据结构——账号、药品、绑定请求、服药记录。
// 说明：页面只依赖这里的模型，不直接碰存储；模型字段与后端表字段一一对应，
//       页面代码不用改。
// =============================================================

/// 用户账号模型
/// 对应后端数据库的 users 表；role 区分老人端(elder)与子女端(child)。
class AppAccount {
  /// 登录用户名（唯一）
  final String username;

  /// 登录密码（前端不保存明文，由后端加密存储）
  String password;

  /// 身份：'elder' 老人端 / 'child' 子女端
  final String role;

  /// 真实姓名 / 称呼
  String realName;

  /// 手机号，作为两端互相绑定的标识（替代原来的用户名绑定）
  String phone;

  /// 头像本地路径（当前未使用）
  String? avatarPath;

  AppAccount({
    required this.username,
    required this.password,
    required this.role,
    required this.realName,
    required this.phone,
    this.avatarPath,
  });

  /// 序列化为 JSON（写入本地存储用）
  Map<String, dynamic> toJson() => {
        'username': username,
        'password': password,
        'role': role,
        'realName': realName,
        'phone': phone,
        'avatarPath': avatarPath,
      };

  /// 从 JSON 还原账号
  factory AppAccount.fromJson(Map<String, dynamic> json) => AppAccount(
        username: json['username'] ?? '',
        password: json['password'] ?? '',
        role: json['role'] ?? 'elder',
        realName: json['realName'] ?? '',
        phone: json['phone'] ?? '',
        avatarPath: json['avatarPath'],
      );
}

/// 药品模型
/// 对应后端数据库的 medicines 表；一种药品一条记录，可归属到某位老人。
class Medicine {
  /// 药品唯一编号
  final String id;

  /// 药品名称（老人端首页顶部大字展示）
  String name;

  /// 药品规格，例如：苯磺酸氨氯地平片 5mg
  String spec;

  /// 一次用量，例如：1片、2粒
  String dosage;

  /// 与进食关系：饭前 / 饭后 / 空腹
  String mealRelation;

  /// 服药时段标签：早餐后 / 午餐后 / 晚餐后 / 睡前
  String timeTag;

  /// 具体服药时间，格式 HH:mm（如 08:30）；用于真实倒计时与漏服判断
  String time;

  /// 子女编写的详细提醒说明（注意事项、禁忌等），老人端点详情查看
  String description;

  /// 药品图片本地路径（子女端上传，老人端照着图片找药）
  String? imagePath;

  /// 所属老人手机号，标明这份药品属于哪位绑定老人
  String ownerPhone;

  Medicine({
    required this.id,
    required this.name,
    this.spec = '',
    this.dosage = '',
    this.mealRelation = '饭后',
    this.timeTag = '早餐后',
    this.time = '',
    this.description = '',
    this.imagePath,
    this.ownerPhone = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'spec': spec,
        'dosage': dosage,
        'mealRelation': mealRelation,
        'timeTag': timeTag,
        'time': time,
        'description': description,
        'imagePath': imagePath,
        'ownerPhone': ownerPhone,
      };

  factory Medicine.fromJson(Map<String, dynamic> json) => Medicine(
        id: json['id'] ?? '',
        name: json['name'] ?? '',
        spec: json['spec'] ?? '',
        dosage: json['dosage'] ?? '',
        mealRelation: json['mealRelation'] ?? '饭后',
        timeTag: json['timeTag'] ?? '早餐后',
        time: json['time'] ?? '',
        description: json['description'] ?? '',
        imagePath: json['imagePath'],
        ownerPhone: json['ownerPhone'] ?? '',
      );
}

/// 绑定请求模型
/// 对应后端数据库的 bindings 表；子女发起、老人同意后才建立绑定关系（双向同意）。
class BindingRequest {
  /// 绑定记录编号（后端主键）
  String id;

  /// 发起绑定的子女手机号
  String childPhone;

  /// 被绑定的老人手机号
  String elderPhone;

  /// 子女姓名（便于老人辨认）
  String childName;

  /// 状态：pending 待同意 / agreed 已同意 / rejected 已拒绝
  String status;

  BindingRequest({
    this.id = '',
    required this.childPhone,
    required this.elderPhone,
    required this.childName,
    this.status = 'pending',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'childPhone': childPhone,
        'elderPhone': elderPhone,
        'childName': childName,
        'status': status,
      };

  factory BindingRequest.fromJson(Map<String, dynamic> json) => BindingRequest(
        id: json['id'] ?? '',
        childPhone: json['childPhone'] ?? '',
        elderPhone: json['elderPhone'] ?? '',
        childName: json['childName'] ?? '',
        status: json['status'] ?? 'pending',
      );
}

/// 单日单药服药记录模型
/// 对应后端数据库的 med_records 表；日历按日期读取这些记录展示服药情况。
class MedRecord {
  /// 对应药品编号
  final String medicineId;

  /// 所属老人手机号，标明这份服药记录归属哪位老人
  String ownerPhone;

  /// 日期，格式 yyyy-MM-dd
  final String date;

  /// 服药时段标签
  final String timeTag;

  /// 是否已经服用
  bool taken;

  /// 实际服用时间戳（未服用为空）
  String takenAt;

  MedRecord({
    required this.medicineId,
    required this.date,
    required this.timeTag,
    this.ownerPhone = '',
    this.taken = false,
    this.takenAt = '',
  });

  Map<String, dynamic> toJson() => {
        'medicineId': medicineId,
        'ownerPhone': ownerPhone,
        'date': date,
        'timeTag': timeTag,
        'taken': taken,
        'takenAt': takenAt,
      };

  factory MedRecord.fromJson(Map<String, dynamic> json) => MedRecord(
        medicineId: json['medicineId'] ?? '',
        ownerPhone: json['ownerPhone'] ?? '',
        date: json['date'] ?? '',
        timeTag: json['timeTag'] ?? '',
        taken: json['taken'] ?? false,
        takenAt: json['takenAt'] ?? '',
      );
}

/// 健康记录模型：血压（高压/低压）与可选心率，归属某位老人。
/// 对应后端数据库的 health_records 表。
class HealthRecord {
  /// 记录唯一编号
  final String id;

  /// 所属老人手机号
  String ownerPhone;

  /// 记录日期 yyyy-MM-dd
  String date;

  /// 记录时刻 HH:mm
  String time;

  /// 收缩压（高压，mmHg）
  int systolic;

  /// 舒张压（低压，mmHg）
  int diastolic;

  /// 心率（次/分）；0 表示未填写
  int heartRate;

  /// 备注（如：头晕、服药后测量）
  String note;

  HealthRecord({
    required this.id,
    required this.ownerPhone,
    required this.date,
    required this.time,
    required this.systolic,
    required this.diastolic,
    this.heartRate = 0,
    this.note = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'ownerPhone': ownerPhone,
        'date': date,
        'time': time,
        'systolic': systolic,
        'diastolic': diastolic,
        'heartRate': heartRate,
        'note': note,
      };

  factory HealthRecord.fromJson(Map<String, dynamic> json) => HealthRecord(
        id: json['id'] ?? '',
        ownerPhone: json['ownerPhone'] ?? '',
        date: json['date'] ?? '',
        time: json['time'] ?? '',
        systolic: json['systolic'] ?? 0,
        diastolic: json['diastolic'] ?? 0,
        heartRate: json['heartRate'] ?? 0,
        note: json['note'] ?? '',
      );
}

/// 单日服药依从性统计结果（趋势页柱状图用）。
class AdherenceDay {
  final String date;
  final int taken;
  final int total;
  const AdherenceDay(this.date, this.taken, this.total);

  /// 完成率 0~1；无药品记为 0。
  double get rate => total == 0 ? 0 : taken / total;
}
