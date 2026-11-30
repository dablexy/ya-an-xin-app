// =============================================================
// 药安心 · 日历页面
// 职责：周视图展示每天服药概况；点击某天进入当日详情，
//       查看各时段药品的服用情况与服用时间。
// =============================================================

import 'package:flutter/material.dart';

import '../api_service.dart';
import '../models.dart';
import '../theme.dart';
import 'elder_page.dart';

String _fmtDate(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// 本周用药日历
class CalendarPage extends StatelessWidget {
  /// 需要查看的老人手机号；不传时按当前登录人（老人端）展示。
  final String? ownerPhone;
  const CalendarPage({super.key, this.ownerPhone});

  @override
  Widget build(BuildContext context) {
    final c = AppColors(Theme.of(context).brightness == Brightness.dark);
    final now = DateTime.now();
    final days = List.generate(7, (i) => now.add(Duration(days: i - 3)));
    final api = ApiService.instance;
    final owner = ownerPhone ?? api.current?.phone ?? '';

    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(
        backgroundColor: c.background,
        iconTheme: IconThemeData(color: c.text),
        title: Text('用药日历', style: TextStyle(color: c.text)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: days.map((d) {
          final date = _fmtDate(d);
          final meds = api.medicinesFor(owner);
          return FutureBuilder(
            future: api.loadRecords(date, ownerPhone: owner),
            builder: (context, _) {
              final records = api.recordsOfOwner(date, owner);
              final takenCount = records.where((r) => r.taken).length;
              final isToday = d.day == now.day && d.month == now.month;
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: c.primaryCard,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ListTile(
                  leading: Icon(
                    takenCount == meds.length && meds.isNotEmpty
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    color: takenCount > 0 ? Colors.greenAccent : c.hint,
                  ),
                  title: Text(
                    '${d.month}月${d.day}日  周${['一','二','三','四','五','六','日'][d.weekday-1]}${isToday ? '（今天）' : ''}',
                    style: TextStyle(color: c.text, fontSize: 18),
                  ),
                  subtitle: Text(
                    meds.isEmpty ? '暂无药品' : '已服 $takenCount / ${meds.length}',
                    style: TextStyle(color: c.subText),
                  ),
                  trailing: Icon(Icons.chevron_right, color: c.hint),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => DayDetailPage(date: date, ownerPhone: owner),
                    ),
                  ),
                ),
              );
            },
          );
        }).toList(),
      ),
    );
  }
}

/// 某日服药详情页：按时段列出当天药品及服用状态。
class DayDetailPage extends StatefulWidget {
  final String date;
  final String? ownerPhone;
  const DayDetailPage({super.key, required this.date, this.ownerPhone});
  @override
  State<DayDetailPage> createState() => _DayDetailPageState();
}

class _DayDetailPageState extends State<DayDetailPage> {
  final _api = ApiService.instance;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final owner = widget.ownerPhone ?? _api.current?.phone ?? '';
    await _api.loadRecords(widget.date, ownerPhone: owner);
    if (mounted) setState(() => _loaded = true);
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors(Theme.of(context).brightness == Brightness.dark);
    final owner = widget.ownerPhone ?? _api.current?.phone ?? '';
    final meds = _api.medicinesFor(owner);
    final records = _api.recordsOfOwner(widget.date, owner);

    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(
        backgroundColor: c.background,
        iconTheme: IconThemeData(color: c.text),
        title: Text(widget.date, style: TextStyle(color: c.text)),
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : meds.isEmpty
              ? Center(child: Text('当天暂无药品', style: TextStyle(color: c.hint)))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: meds.map((m) {
                    final rec = records
                        .where((r) => r.medicineId == m.id)
                        .cast<MedRecord?>()
                        .firstWhere((r) => r != null, orElse: () => null);
                    final taken = rec?.taken ?? false;
                    return Card(
                      color: c.card,
                      child: ListTile(
                        leading: Icon(
                          taken ? Icons.check_circle : Icons.radio_button_unchecked,
                          color: taken ? Colors.green : c.hint,
                        ),
                        title: Text(m.name,
                            style: TextStyle(color: c.text, fontWeight: FontWeight.bold)),
                        subtitle: Text(
                          '${m.timeTag}${m.time.isEmpty ? '' : ' ${m.time}'} · ${m.dosage} · ${m.mealRelation}'
                          '${taken ? '\n服用时间：${rec!.takenAt}' : ''}',
                          style: TextStyle(color: c.subText),
                        ),
                        trailing: taken
                            ? const Text('已服用', style: TextStyle(color: Colors.green, fontSize: 16))
                            : TextButton(
                                onPressed: () async {
                                  await _api.markTaken(m, widget.date);
                                  setState(() {});
                                },
                                child: const Text('补打卡'),
                              ),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => MedicineDetailPage(medicineId: m.id)),
                        ),
                      ),
                    );
                  }).toList(),
                ),
    );
  }
}
