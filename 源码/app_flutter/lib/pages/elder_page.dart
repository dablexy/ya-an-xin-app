// =============================================================
// 药安心 · 老人端页面
// 职责：老人端首页（多药品横向翻页、到点提醒、SOS拨号）与药品详情页。
// =============================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api_service.dart';
import '../models.dart';
import '../notification_service.dart';
import '../theme.dart';
import '../widgets/med_image.dart';
import 'calendar_page.dart';
import 'settings_page.dart';
import 'health_page.dart';

/// 老人端首页
class ElderPage extends StatefulWidget {
  const ElderPage({super.key});
  @override
  State<ElderPage> createState() => _ElderPageState();
}

class _ElderPageState extends State<ElderPage> with WidgetsBindingObserver {
  final _api = ApiService.instance;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startTicker();
    _checkReminder();
    _refreshAll(); // 进页面先从后端同步一次（另一台手机的改动要刷新才可见）
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  /// APP 从后台切回前台时同步一次：子女刚加的药、刚发的绑定都能立刻出现
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshAll();
  }

  /// 从后端重新拉药品、绑定关系、当天记录，刷新后界面随 ticker 自动更新
  bool _refreshing = false;
  Future<void> _refreshAll() async {
    if (_refreshing) return;
    _refreshing = true;
    final owner = _api.current?.phone ?? '';
    try {
      await _api.refreshMedicines();
      await _api.refreshBindings();
      await _api.loadRecords(_today(), ownerPhone: owner);
    } catch (_) {}
    _refreshing = false;
    if (mounted) setState(() {});
  }

  /// 每秒刷新一次界面，让倒计时、漏服状态保持实时。
  void _startTicker() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (mounted) setState(() {});
    });
  }

  String _today() {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  String _fmt(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.inHours)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
  }

  /// 打开 APP 时检查：只提醒"已到点却还没服"的药，未到点的不打扰。
  Future<void> _checkReminder() async {
    final today = _today();
    final owner = _api.current?.phone ?? '';
    await _api.loadRecords(today, ownerPhone: owner);
    final missed = _api.missedOn(owner, today);
    if (missed.isNotEmpty && mounted) {
      final first = missed.first;
      // 本机通知栏提醒
      // ignore: unawaited_futures
      NotificationService.showReminder('服药提醒', '该吃 ${first.name} 了');
      if (mounted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('服药提醒'),
            content: Text('以下 ${missed.length} 种药已到点还未服用：\n${missed.map((m) => m.name).join("、")}'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('知道了'),
              ),
            ],
          ),
        );
      }
    }
  }

  /// 标记当前药品已服用。
  Future<void> _takeMedicine(Medicine med) async {
    await _api.markTaken(med, _today());
    if (mounted) {
      setState(() {});
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('已记录 ✓')));
    }
  }

  /// 拨打绑定子女的电话（联系家人）。
  Future<void> _callChild(AppAccount child) async {
    final uri = Uri.parse('tel:${child.phone}');
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  /// 弹出已绑定子女列表，供老人一键拨打。
  void _showFamilyContacts() {
    final children = _api.boundChildrenForElder(_api.current?.phone ?? '');
    if (children.isEmpty) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('联系家人'),
          content: const Text('还没有绑定子女，请先让家人在子女端发起绑定。'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('知道了')),
          ],
        ),
      );
      return;
    }
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('联系家人'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: children
              .map((ch) => ListTile(
                    leading: const Icon(Icons.phone, color: Colors.green),
                    title: Text(ch.realName, style: const TextStyle(fontSize: 18)),
                    subtitle: Text(ch.phone),
                    onTap: () {
                      Navigator.pop(ctx);
                      _callChild(ch);
                    },
                  ))
              .toList(),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('关闭')),
        ],
      ),
    );
  }

  /// 倒计时展示块：都服完 / 未到点倒计时 / 已过点提醒，三种状态。
  Widget _countdownBlock(AppColors c, Medicine? nextMed) {
    if (nextMed == null) {
      return Column(children: [
        const Icon(Icons.check_circle, color: Colors.greenAccent, size: 56),
        const SizedBox(height: 4),
        Text('今日药品已服完 ✓',
            style: TextStyle(color: c.text, fontSize: 22)),
      ]);
    }
    final scheduled = _api.scheduledToday(nextMed);
    if (scheduled == null) {
      return Column(children: [
        Text('下一次：${nextMed.name}',
            style: TextStyle(color: c.text, fontSize: 22)),
        const SizedBox(height: 4),
        Text(nextMed.timeTag, style: TextStyle(color: c.subText, fontSize: 16)),
      ]);
    }
    if (scheduled.isAfter(DateTime.now())) {
      final diff = scheduled.difference(DateTime.now());
      return Column(children: [
        Text('距离 ${nextMed.name} 服药',
            style: TextStyle(color: c.subText, fontSize: 15)),
        const SizedBox(height: 4),
        Text(_fmt(diff),
            style: const TextStyle(
                color: Colors.greenAccent,
                fontSize: 44,
                fontWeight: FontWeight.bold,
                letterSpacing: 3)),
        Text('计划时间 ${nextMed.time}',
            style: TextStyle(color: c.subText, fontSize: 14)),
      ]);
    }
    return Column(children: [
      const Icon(Icons.alarm, color: Colors.redAccent, size: 48),
      const SizedBox(height: 4),
      Text('${nextMed.name} 已到点',
          style: TextStyle(color: c.text, fontSize: 22)),
      Text('计划 ${nextMed.time}，请尽快服用',
          style: TextStyle(color: c.subText, fontSize: 14)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors(Theme.of(context).brightness == Brightness.dark);
    final owner = _api.current?.phone ?? '';
    final groups = _api.medicinesGrouped(owner);
    final today = _today();
    final progress = _api.todayProgress(owner, today);
    final nextMed = _api.nextUpcoming(owner, today);
    final pendingCount = _api.pendingForElder(owner).length;

    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 顶部：称呼 + 入口按钮（日历、联系家人、设置）
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${_api.current?.realName ?? '长辈'}，你好',
                          style: TextStyle(color: c.text, fontSize: 22)),
                      Text('手机号：${_api.current?.phone ?? ''}',
                          style: TextStyle(color: c.hint, fontSize: 13)),
                    ],
                  ),
                  Row(children: [
                    IconButton(
                      icon: Icon(Icons.refresh, color: c.subText, size: 24),
                      tooltip: '刷新',
                      onPressed: _refreshAll,
                    ),
                    IconButton(
                      icon: Icon(Icons.calendar_today, color: c.subText, size: 24),
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const CalendarPage()),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.monitor_heart, color: c.subText, size: 24),
                      tooltip: '健康记录',
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => HealthRecordsPage(ownerPhone: owner),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.phone_in_talk, color: c.subText, size: 24),
                      tooltip: '联系家人',
                      onPressed: _showFamilyContacts,
                    ),
                    // 设置按钮：有待处理绑定时显示红点数字
                    Stack(
                      alignment: Alignment.topRight,
                      children: [
                        IconButton(
                          icon: Icon(Icons.settings, color: c.subText, size: 24),
                          onPressed: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => const SettingsPage()),
                            );
                            if (mounted) setState(() {});
                          },
                        ),
                        if (pendingCount > 0)
                          Container(
                            margin: const EdgeInsets.only(top: 6, right: 6),
                            padding: const EdgeInsets.all(2),
                            decoration: const BoxDecoration(
                              color: Colors.red,
                              shape: BoxShape.circle,
                            ),
                            constraints: const BoxConstraints(
                                minWidth: 16, minHeight: 16),
                            child: Text(
                              '$pendingCount',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                      ],
                    ),
                  ]),
                ],
              ),
              const SizedBox(height: 20),

              // 今日服药进度
              Center(
                child: Text(
                  '今日已服 ${progress.$1} / ${progress.$2} 种',
                  style: TextStyle(color: c.subText, fontSize: 16),
                ),
              ),
              const SizedBox(height: 8),

              // 倒计时：根据下一次服药的真实计划时间计算
              Center(
                child: _countdownBlock(c, nextMed),
              ),
              const SizedBox(height: 16),

              // 按时段归组的药品列表：同一顿要吃的几种药放在一组
              Expanded(
                child: groups.isEmpty
                    ? _emptyHint(c)
                    : ListView(
                        children: groups
                            .map((g) => _groupCard(c, g))
                            .toList(),
                      ),
              ),
              const SizedBox(height: 16),

              // SOS 紧急求助（朗读按钮已按要求移除）
              SizedBox(
                width: double.infinity,
                height: 64,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16))),
                  onPressed: _showSosDialog,
                  child: const Text('SOS 紧急求助',
                      style: TextStyle(
                          fontSize: 24,
                          color: Colors.white,
                          fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _emptyHint(AppColors c) => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.medication_outlined, size: 64, color: c.hint),
            const SizedBox(height: 12),
            Text('暂无药品，请联系子女添加',
                style: TextStyle(color: c.subText, fontSize: 18)),
          ],
        ),
      );

  /// 一个时段分组卡片：组标题（时段、计划钟点、组内进度）+ 组内每种药一行。
  Widget _groupCard(AppColors c, MedGroup g) {
    final today = _today();
    final takenCount = g.meds.where((m) => _api.isTaken(m.id, today)).length;
    final repTime =
        g.meds.map((m) => m.time).firstWhere((t) => t.isNotEmpty, orElse: () => '');
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.primaryCard,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(g.timeTag,
                  style: TextStyle(
                      color: c.text, fontSize: 22, fontWeight: FontWeight.bold)),
              Text('已服 $takenCount / ${g.meds.length}',
                  style: TextStyle(color: c.subText, fontSize: 15)),
            ],
          ),
          if (repTime.isNotEmpty)
            Text('计划 $repTime',
                style: TextStyle(color: c.subText, fontSize: 14)),
          const SizedBox(height: 8),
          ...g.meds.map((m) => _medRow(c, m)),
        ],
      ),
    );
  }

  /// 组内单个药品行：缩略图、药名用量、详情入口、打卡按钮。
  Widget _medRow(AppColors c, Medicine med) {
    final today = _today();
    final taken = _api.isTaken(med.id, today);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 56,
              height: 56,
              child: MedImage(
                path: med.imagePath,
                fit: BoxFit.cover,
                fallbackIcon: med.imagePath == null
                    ? Icons.image_outlined
                    : Icons.medication,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(med.name,
                    style: TextStyle(
                        color: c.text, fontSize: 20, fontWeight: FontWeight.bold)),
                Text(
                    '${med.dosage}${med.spec.isEmpty ? '' : ' · ${med.spec}'}',
                    style: TextStyle(color: c.subText, fontSize: 14)),
              ],
            ),
          ),
          IconButton(
            icon: Icon(Icons.info_outline, color: c.subText, size: 22),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => MedicineDetailPage(medicineId: med.id)),
            ),
          ),
          SizedBox(
            width: 96,
            height: 48,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: taken ? Colors.grey : const Color(0xFF2E9E5B),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                padding: EdgeInsets.zero,
              ),
              onPressed: taken ? null : () => _takeMedicine(med),
              child: Text(taken ? '已服 ✓' : '我吃了',
                  style: const TextStyle(
                      fontSize: 16,
                      color: Colors.white,
                      fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  /// SOS 确认弹窗：确认后调起系统拨号界面。
  void _showSosDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('紧急求助'),
        content: Text(_api.emergencyPhone.isNotEmpty
            ? '将拨打：${_api.emergencyPhone}\n确认拨打？'
            : '尚未设置紧急电话\n请先到设置页填写'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          if (_api.emergencyPhone.isNotEmpty)
            TextButton(
              onPressed: () async {
                Navigator.pop(ctx);
                final uri = Uri.parse('tel:${_api.emergencyPhone}');
                if (await canLaunchUrl(uri)) await launchUrl(uri);
              },
              child: const Text('拨打', style: TextStyle(color: Colors.red)),
            ),
        ],
      ),
    );
  }
}

// ------------------------- 药品详情页 -------------------------

/// 药品详情页：展示药品名称、规格、用量、进食关系、时段与子女编写的说明。
class MedicineDetailPage extends StatelessWidget {
  final String medicineId;
  const MedicineDetailPage({super.key, required this.medicineId});

  @override
  Widget build(BuildContext context) {
    final c = AppColors(Theme.of(context).brightness == Brightness.dark);
    final med = ApiService.instance.medicineById(medicineId);
    if (med == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('药品详情')),
        body: const Center(child: Text('药品不存在')),
      );
    }
    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(
        backgroundColor: c.background,
        iconTheme: IconThemeData(color: c.text),
        title: Text('药品详情', style: TextStyle(color: c.text)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (med.imagePath != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: MedImage(
                  path: med.imagePath,
                  width: double.infinity,
                  height: 200,
                  fit: BoxFit.cover,
                  fallbackIcon: Icons.medication,
                ),
              ),
            const SizedBox(height: 20),
            Text(med.name,
                style: TextStyle(color: c.text, fontSize: 28, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            _row(c, '规格', med.spec.isEmpty ? '—' : med.spec),
            _row(c, '一次用量', med.dosage.isEmpty ? '—' : med.dosage),
            _row(c, '进食关系', med.mealRelation),
            _row(c, '服药时段', med.timeTag),
            _row(c, '计划时间', med.time.isEmpty ? '—' : med.time),
            const SizedBox(height: 16),
            Text('注意事项 / 说明',
                style: TextStyle(color: c.subText, fontSize: 16)),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(med.description.isEmpty ? '暂无说明' : med.description,
                  style: TextStyle(color: c.text, fontSize: 16, height: 1.6)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(AppColors c, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          SizedBox(width: 90, child: Text(label, style: TextStyle(color: c.subText))),
          Expanded(child: Text(value, style: TextStyle(color: c.text, fontSize: 16))),
        ],
      ),
    );
  }
}
