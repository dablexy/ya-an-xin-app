// =============================================================
// 药安心 · 健康趋势页
// 职责：近 7 天服药完成率柱状图 + 近期血压记录；纯 Flutter 自绘，不依赖图表包。
// =============================================================

import 'package:flutter/material.dart';

import '../api_service.dart';
import '../models.dart';
import '../theme.dart';

/// 健康趋势页：[ownerPhone] 为要查看的老人手机号。
class TrendPage extends StatefulWidget {
  final String ownerPhone;
  const TrendPage({super.key, required this.ownerPhone});

  @override
  State<TrendPage> createState() => _TrendPageState();
}

class _TrendPageState extends State<TrendPage> {
  final _api = ApiService.instance;
  late Future<List<AdherenceDay>> _adherenceFuture;

  static const _week = ['一', '二', '三', '四', '五', '六', '日'];

  @override
  void initState() {
    super.initState();
    _adherenceFuture = _api.adherenceLast7Days(widget.ownerPhone);
  }

  String _weekLabel(String date) {
    final dt = DateTime.tryParse(date);
    if (dt == null) return date.substring(5);
    return '周${_week[dt.weekday - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors(Theme.of(context).brightness == Brightness.dark);
    final records = _api.healthRecordsOf(widget.ownerPhone).take(7).toList();

    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(
        backgroundColor: c.background,
        iconTheme: IconThemeData(color: c.text),
        title: Text('健康趋势', style: TextStyle(color: c.text)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 近 7 天服药完成率
            Text('近 7 天服药情况',
                style: TextStyle(color: c.text, fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Card(
              color: c.card,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: FutureBuilder<List<AdherenceDay>>(
                  future: _adherenceFuture,
                  builder: (context, snap) {
                    if (!snap.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final days = snap.data!;
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: days.map((d) => _bar(c, d)).toList(),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 20),

            // 近期血压记录
            Text('近期血压',
                style: TextStyle(color: c.text, fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            if (records.isEmpty)
              Card(
                color: c.card,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('暂无血压记录',
                      style: TextStyle(color: c.subText, fontSize: 15)),
                ),
              )
            else
              ...records.map((r) => _bloodCard(c, r)),
          ],
        ),
      ),
    );
  }

  /// 单根服药完成率柱条。
  Widget _bar(AppColors c, AdherenceDay d) {
    final height = 120 * d.rate;
    return Expanded(
      child: Column(
        children: [
          Text('${d.taken}/${d.total}',
              style: TextStyle(color: c.subText, fontSize: 12)),
          const SizedBox(height: 6),
          Container(
            width: 22,
            height: 120,
            decoration: BoxDecoration(
              color: c.divider,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Container(
                width: 22,
                height: height <= 0 ? 2 : height,
                decoration: BoxDecoration(
                  color: d.total == 0 ? c.hint : Colors.green,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(_weekLabel(d.date),
              style: TextStyle(color: c.subText, fontSize: 12)),
        ],
      ),
    );
  }

  /// 单条血压记录。
  Widget _bloodCard(AppColors c, HealthRecord r) {
    final high = r.systolic >= 140 || r.diastolic >= 90;
    final low = r.systolic < 90 || r.diastolic < 60;
    final Color dot = high
        ? Colors.redAccent
        : (low ? Colors.orange : Colors.green);
    return Card(
      color: c.card,
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: CircleAvatar(backgroundColor: dot.withOpacity(0.2), child: Icon(Icons.favorite, color: dot, size: 20)),
        title: Text('${r.systolic}/${r.diastolic} mmHg',
            style: TextStyle(color: c.text, fontSize: 18, fontWeight: FontWeight.bold)),
        subtitle: Text(
          '${r.date} ${r.time}${r.heartRate > 0 ? ' · 心率 ${r.heartRate}' : ''}${r.note.isEmpty ? '' : ' · ${r.note}'}',
          style: TextStyle(color: c.subText, fontSize: 13),
        ),
      ),
    );
  }
}
