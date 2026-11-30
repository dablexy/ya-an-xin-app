// =============================================================
// 药安心 · 子女端页面
// 职责：绑定老人（手机号 + 双向同意）、查看老人用药、帮老人录入药品
//       （含药品图片上传、规格用量与说明编写）；另含老人端的绑定请求页。
// =============================================================

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../api_service.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/med_image.dart';
import 'calendar_page.dart';
import 'settings_page.dart';
import 'login_page.dart';
import 'trend_page.dart';
import 'health_page.dart';

/// 子女端首页
class ChildPage extends StatefulWidget {
  const ChildPage({super.key});
  @override
  State<ChildPage> createState() => _ChildPageState();
}

class _ChildPageState extends State<ChildPage> with WidgetsBindingObserver {
  final _api = ApiService.instance;
  AppAccount? _selectedElder; // 当前选中查看的绑定老人

  String _today() {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// 从后台切回前台时同步，老人刚打卡的记录能立刻看到
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _sync();
  }

  bool _syncing = false;
  /// 从后端重新拉绑定关系、药品、当天记录（跨设备必须刷新才看得到对方的改动）
  Future<void> _sync() async {
    if (_syncing) return;
    _syncing = true;
    try {
      await _api.refreshBindings();
      final elders = _api.boundEldersForChild(_api.current?.phone ?? '');
      if (elders.isNotEmpty &&
          (_selectedElder == null ||
              !elders.any((e) => e.phone == _selectedElder!.phone))) {
        _selectedElder = elders.first;
      }
      await _api.refreshMedicines();
      await _api.loadRecords(_today(), ownerPhone: _selectedElder?.phone);
    } catch (_) {}
    _syncing = false;
    if (mounted) setState(() {});
  }

  /// 打开绑定发起弹窗：填写老人手机号。
  void _openBindDialog() {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('绑定老人账号'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(labelText: '老人手机号'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          TextButton(
            onPressed: () async {
              final elderPhone = ctrl.text.trim();
              if (elderPhone.length != 11) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('请输入 11 位手机号')),
                );
                return;
              }
              await _api.sendBindingRequest(
                childPhone: _api.current?.phone ?? '',
                elderPhone: elderPhone,
                childName: _api.current?.realName ?? '子女',
              );
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) {
                setState(() {});
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('绑定请求已发送，等待老人同意')),
                );
              }
            },
            child: const Text('发送请求'),
          ),
        ],
      ),
    );
  }

  /// 跳转药品录入/编辑页。
  void _openMedicineForm([Medicine? med]) {
    if (_selectedElder == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请先绑定并选择一位老人')),
      );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MedicineFormPage(
          ownerPhone: _selectedElder!.phone,
          medicine: med,
        ),
      ),
    ).then((_) => setState(() {}));
  }

  /// 跳转健康记录页（为选中老人记录血压）。
  void _openHealth() {
    if (_selectedElder == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请先绑定并选择一位老人')),
      );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => HealthRecordsPage(ownerPhone: _selectedElder!.phone),
      ),
    );
  }

  /// 删除药品：先弹确认框，避免误删。
  Future<void> _confirmDelete(Medicine m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除药品'),
        content: Text('确定删除「${m.name}」吗？删除后不可恢复。'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('删除', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (ok == true) {
      await _api.deleteMedicine(m.id);
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('药品已删除')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors(Theme.of(context).brightness == Brightness.dark);
    final elders = _api.boundEldersForChild(_api.current?.phone ?? '');
    final meds = _selectedElder == null
        ? <Medicine>[]
        : _api.medicinesFor(_selectedElder!.phone);
    final missed = _selectedElder == null
        ? <Medicine>[]
        : _api.missedOn(_selectedElder!.phone, _today());

    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(
        backgroundColor: c.background,
        iconTheme: IconThemeData(color: c.text),
        title: Text('${_api.current?.realName ?? '子女'} · 子女端',
            style: TextStyle(color: c.text)),
        actions: [
          IconButton(
            icon: Icon(Icons.refresh, color: c.subText),
            tooltip: '刷新',
            onPressed: _sync,
          ),
          IconButton(
            icon: Icon(Icons.calendar_today, color: c.subText),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    CalendarPage(ownerPhone: _selectedElder?.phone),
              ),
            ),
          ),
          IconButton(
            icon: Icon(Icons.monitor_heart, color: c.subText),
            tooltip: '健康趋势',
            onPressed: () {
              if (_selectedElder == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('请先选择一位老人')));
                return;
              }
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => TrendPage(ownerPhone: _selectedElder!.phone),
                ),
              );
            },
          ),
          IconButton(
            icon: Icon(Icons.settings, color: c.subText),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingsPage()),
            ),
          ),
          IconButton(
            icon: Icon(Icons.logout, color: c.subText),
            onPressed: () async {
              final nav = Navigator.of(context);
              await _api.logout();
              if (!mounted) return;
              nav.pushReplacement(
                MaterialPageRoute(builder: (_) => const LoginPage()),
              );
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 绑定老人入口
          Card(
            color: c.card,
            child: ListTile(
              leading: const Icon(Icons.link, color: Colors.green),
              title: Text('绑定老人账号',
                  style: TextStyle(fontWeight: FontWeight.bold, color: c.text)),
              subtitle: Text(elders.isEmpty ? '尚未绑定老人' : '已绑定 ${elders.length} 位老人',
                  style: TextStyle(color: c.subText)),
              trailing: IconButton(icon: const Icon(Icons.add), onPressed: _openBindDialog),
            ),
          ),
          const SizedBox(height: 12),

          // 已绑定老人列表
          ...elders.map((e) => Card(
                color: c.card,
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFF1E5B33),
                    child: Icon(Icons.person, color: Colors.white),
                  ),
                  title: Text(e.realName,
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: c.text)),
                  subtitle: Text(e.phone, style: TextStyle(color: c.subText)),
                  trailing: Radio<String>(
                    value: e.phone,
                    groupValue: _selectedElder?.phone,
                    activeColor: Colors.green,
                    onChanged: (_) {
                      setState(() => _selectedElder = e);
                      _api.loadRecords(_today(), ownerPhone: e.phone).then((_) {
                        if (mounted) setState(() {});
                      });
                    },
                  ),
                ),
              )),
          const SizedBox(height: 16),

          // 今日异常提醒：已到点但老人还未服用的药品
          if (missed.isNotEmpty)
            Card(
              color: c.card,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      const Icon(Icons.warning_amber, color: Colors.red),
                      const SizedBox(width: 8),
                      Text('今日异常提醒（${missed.length} 种未服）',
                          style: TextStyle(
                              color: c.text,
                              fontWeight: FontWeight.bold,
                              fontSize: 16)),
                    ]),
                    const SizedBox(height: 8),
                    ...missed.map((m) => ListTile(
                          dense: true,
                          leading: const Icon(Icons.priority_high,
                              color: Colors.red),
                          title: Text(m.name,
                              style: TextStyle(color: c.text)),
                          subtitle: Text(
                              m.time.isEmpty
                                  ? '已到点，尚未记录服用'
                                  : '计划 ${m.time}，尚未记录服用',
                              style: TextStyle(color: c.subText)),
                        )),
                  ],
                ),
              ),
            ),
          if (missed.isNotEmpty) const SizedBox(height: 16),

          // 选中老人的药品
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(_selectedElder == null ? '药品列表' : '${_selectedElder!.realName} 的药品',
                  style: TextStyle(color: c.text, fontSize: 18, fontWeight: FontWeight.bold)),
              Row(children: [
                TextButton.icon(
                  onPressed: _openHealth,
                  icon: const Icon(Icons.monitor_heart_outlined),
                  label: const Text('记录血压'),
                ),
                TextButton.icon(
                  onPressed: () => _openMedicineForm(),
                  icon: const Icon(Icons.add),
                  label: const Text('添加药品'),
                ),
              ]),
            ],
          ),
          ...meds.map((m) => Card(
                color: c.card,
                child: ListTile(
                  leading: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: MedImage(
                            path: m.imagePath,
                            width: 48,
                            height: 48,
                            fallbackIcon: Icons.medication,
                          ),
                        ),
                  title: Text(m.name,
                      style: TextStyle(color: c.text, fontWeight: FontWeight.bold)),
                  subtitle: Text(
                      '${m.timeTag}${m.time.isEmpty ? '' : ' ${m.time}'} · ${m.dosage} · ${m.mealRelation}',
                      style: TextStyle(color: c.subText)),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: Icon(Icons.edit, color: c.subText),
                        onPressed: () => _openMedicineForm(m),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.red),
                        onPressed: () => _confirmDelete(m),
                      ),
                    ],
                  ),
                ),
              )),
          if (meds.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(child: Text('暂无药品', style: TextStyle(color: c.hint))),
            ),
        ],
      ),
    );
  }
}

// ------------------------- 药品录入 / 编辑表单 -------------------------

/// 子女帮老人录入药品：药名、规格、一次用量、进食关系、时段、说明、药品图片。
class MedicineFormPage extends StatefulWidget {
  final String ownerPhone;
  final Medicine? medicine;
  const MedicineFormPage({super.key, required this.ownerPhone, this.medicine});

  @override
  State<MedicineFormPage> createState() => _MedicineFormPageState();
}

class _MedicineFormPageState extends State<MedicineFormPage> {
  final _api = ApiService.instance;
  late TextEditingController _name;
  late TextEditingController _spec;
  late TextEditingController _dosage;
  late TextEditingController _desc;
  String _meal = '饭后';
  String _timeTag = '早餐后';
  String _time = ''; // 计划服药时间 HH:mm
  String? _imagePath;

  final _meals = ['饭前', '饭后', '空腹'];
  final _tags = ['早餐后', '午餐后', '晚餐后', '睡前'];

  @override
  void initState() {
    super.initState();
    final m = widget.medicine;
    _name = TextEditingController(text: m?.name ?? '');
    _spec = TextEditingController(text: m?.spec ?? '');
    _dosage = TextEditingController(text: m?.dosage ?? '');
    _desc = TextEditingController(text: m?.description ?? '');
    _meal = m?.mealRelation ?? '饭后';
    _timeTag = m?.timeTag ?? '早餐后';
    _time = m?.time ?? '';
    _imagePath = m?.imagePath;
  }

  @override
  void dispose() {
    _name.dispose();
    _spec.dispose();
    _dosage.dispose();
    _desc.dispose();
    super.dispose();
  }

  /// 选择药品图片：source 区分相机拍照或相册选图，选中后持久化保存。
  Future<void> _pickImage(ImageSource source) async {
    final picker = ImagePicker();
    final img = await picker.pickImage(source: source);
    final path = await _api.saveImagePersistent(img);
    if (path != null) setState(() => _imagePath = path);
  }

  /// 打开系统时间选择器，填写计划服药钟点。
  Future<void> _pickTime() async {
    TimeOfDay init = TimeOfDay.now();
    if (_time.isNotEmpty) {
      final p = _time.split(':');
      if (p.length == 2) {
        init = TimeOfDay(
            hour: int.tryParse(p[0]) ?? 8, minute: int.tryParse(p[1]) ?? 0);
      }
    }
    final picked = await showTimePicker(context: context, initialTime: init);
    if (picked != null) {
      setState(() => _time =
          '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}');
    }
  }

  /// 点击图片框：弹出"拍照 / 相册"两个来源供选择。
  void _chooseImageSource() {
    showModalBottomSheet(
      context: context,
      builder: (sheetCtx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('拍照'),
              onTap: () {
                Navigator.pop(sheetCtx);
                _pickImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('从相册选择'),
              onTap: () {
                Navigator.pop(sheetCtx);
                _pickImage(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  /// 保存药品（新增或更新）。
  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('请填写药名')));
      return;
    }
    if (widget.medicine == null) {
      final med = Medicine(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        name: _name.text.trim(),
        spec: _spec.text.trim(),
        dosage: _dosage.text.trim(),
        mealRelation: _meal,
        timeTag: _timeTag,
        time: _time,
        description: _desc.text.trim(),
        imagePath: _imagePath,
        ownerPhone: widget.ownerPhone,
      );
      await _api.addMedicine(med);
    } else {
      final m = widget.medicine!;
      m.name = _name.text.trim();
      m.spec = _spec.text.trim();
      m.dosage = _dosage.text.trim();
      m.mealRelation = _meal;
      m.timeTag = _timeTag;
      m.time = _time;
      m.description = _desc.text.trim();
      m.imagePath = _imagePath;
      await _api.updateMedicine(m);
    }
    if (mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('药品已保存 ✓')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors(Theme.of(context).brightness == Brightness.dark);
    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(
        backgroundColor: c.background,
        iconTheme: IconThemeData(color: c.text),
        title: Text(widget.medicine == null ? '添加药品' : '编辑药品',
            style: TextStyle(color: c.text)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 药品图片框：支持拍照或相册选图，老人照着图片找药
            GestureDetector(
              onTap: _chooseImageSource,
              child: Container(
                height: 160,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: c.divider),
                ),
                clipBehavior: Clip.antiAlias,
                child: _imagePath != null
                    ? MedImage(
                        path: _imagePath,
                        fit: BoxFit.cover,
                        fallbackIcon: Icons.broken_image,
                      )
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add_a_photo, size: 40, color: c.hint),
                          const SizedBox(height: 8),
                          Text('上传药品图片，方便老人对照找药',
                              style: TextStyle(color: c.hint, fontSize: 14)),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 20),
            _field(c, _name, '药名'),
            _field(c, _spec, '规格（如：苯磺酸氨氯地平片 5mg）'),
            _field(c, _dosage, '一次用量（如：1片）'),
            const SizedBox(height: 12),
            Text('进食关系', style: TextStyle(color: c.subText)),
            _dropdown(_meals, _meal, (v) => setState(() => _meal = v!), c),
            Text('服药时段', style: TextStyle(color: c.subText)),
            _dropdown(_tags, _timeTag, (v) => setState(() => _timeTag = v!), c),
            const SizedBox(height: 12),
            Text('计划服药时间', style: TextStyle(color: c.subText)),
            InkWell(
              onTap: _pickTime,
              child: InputDecorator(
                decoration: InputDecoration(
                  enabledBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: c.divider)),
                ),
                child: Row(children: [
                  Icon(Icons.access_time, color: c.hint),
                  const SizedBox(width: 12),
                  Text(_time.isEmpty ? '选择钟点（如 08:30）' : _time,
                      style: TextStyle(
                          color: _time.isEmpty ? c.hint : c.text, fontSize: 16)),
                ]),
              ),
            ),
            const SizedBox(height: 12),
            Text('注意事项 / 提醒说明', style: TextStyle(color: c.subText)),
            TextField(
              controller: _desc,
              maxLines: 3,
              style: TextStyle(color: c.text),
              decoration: InputDecoration(
                hintText: '如：饭后服用，不可与西柚同服',
                hintStyle: TextStyle(color: c.hint),
                enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: c.divider)),
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2E9E5B)),
                onPressed: _save,
                child: const Text('保存药品', style: TextStyle(fontSize: 18, color: Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(AppColors c, TextEditingController ctrl, String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: ctrl,
        style: TextStyle(color: c.text),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(color: c.hint),
          enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: c.divider)),
        ),
      ),
    );
  }

  Widget _dropdown(List<String> items, String value, ValueChanged<String?> onChanged, AppColors c) {
    return DropdownButton<String>(
      value: value,
      dropdownColor: c.card,
      style: TextStyle(color: c.text),
      items: items.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
      onChanged: onChanged,
    );
  }
}

// ------------------------- 老人端：绑定请求同意页 -------------------------

/// 老人端查看子女发来的绑定请求，同意或拒绝（双向同意后才建立绑定）。
class BindingIncomingPage extends StatefulWidget {
  const BindingIncomingPage({super.key});
  @override
  State<BindingIncomingPage> createState() => _BindingIncomingPageState();
}

class _BindingIncomingPageState extends State<BindingIncomingPage> {
  final _api = ApiService.instance;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  /// 打开页面就从后端重新拉一次，否则另一台手机刚发的申请看不到
  Future<void> _refresh() async {
    await _api.refreshBindings();
    if (!mounted) return;
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors(Theme.of(context).brightness == Brightness.dark);
    final requests = _api.pendingForElder(_api.current?.phone ?? '');
    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(
        backgroundColor: c.background,
        iconTheme: IconThemeData(color: c.text),
        title: Text('绑定请求', style: TextStyle(color: c.text)),
        actions: [
          IconButton(
            icon: Icon(Icons.refresh, color: c.text),
            onPressed: () {
              setState(() => _loading = true);
              _refresh();
            },
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : requests.isEmpty
              ? Center(child: Text('暂无待处理的绑定请求',
                  style: TextStyle(color: c.hint)))
              : RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: requests.map((r) => Card(
                          color: c.card,
                          child: ListTile(
                            leading:
                                const Icon(Icons.person_add, color: Colors.green),
                            title: Text('${r.childName}（${r.childPhone}）',
                                style: TextStyle(
                                    color: c.text,
                                    fontWeight: FontWeight.bold)),
                            subtitle: const Text('请求绑定您为家人'),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.check,
                                      color: Colors.green),
                                  onPressed: () async {
                                    await _api.respondBinding(
                                        r.childPhone, r.elderPhone, true);
                                    setState(() {});
                                  },
                                ),
                                IconButton(
                                  icon: const Icon(Icons.close, color: Colors.red),
                                  onPressed: () async {
                                    await _api.respondBinding(
                                        r.childPhone, r.elderPhone, false);
                                    setState(() {});
                                  },
                                ),
                              ],
                            ),
                          ),
                        )).toList(),
                  ),
                ),
    );
  }
}
