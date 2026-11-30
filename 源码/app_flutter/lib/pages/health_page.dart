// =============================================================
// 药安心 · 健康记录页（血压 / 心率）
// 职责：查看某位老人近期健康记录；录入高压、低压、可选心率与备注。
//       异常仅做温和提示，不替代医生诊断。
// =============================================================

import 'package:flutter/material.dart';

import '../api_service.dart';
import '../models.dart';
import '../theme.dart';

/// 健康记录列表页：[ownerPhone] 为记录归属的老人手机号。
class HealthRecordsPage extends StatefulWidget {
  final String ownerPhone;
  const HealthRecordsPage({super.key, required this.ownerPhone});

  @override
  State<HealthRecordsPage> createState() => _HealthRecordsPageState();
}

class _HealthRecordsPageState extends State<HealthRecordsPage> {
  final _api = ApiService.instance;

  @override
  Widget build(BuildContext context) {
    final c = AppColors(Theme.of(context).brightness == Brightness.dark);
    final records = _api.healthRecordsOf(widget.ownerPhone);

    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(
        backgroundColor: c.background,
        iconTheme: IconThemeData(color: c.text),
        title: Text('健康记录', style: TextStyle(color: c.text)),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2E9E5B)),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => HealthRecordFormPage(
                        ownerPhone: widget.ownerPhone),
                  ),
                ).then((_) => setState(() {})),
                icon: const Icon(Icons.add, color: Colors.white),
                label: const Text('记录血压',
                    style: TextStyle(fontSize: 18, color: Colors.white)),
              ),
            ),
            const SizedBox(height: 16),
            if (records.isEmpty)
              Expanded(
                child: Center(
                  child: Text('还没有健康记录，点上方按钮记录第一次',
                      style: TextStyle(color: c.subText, fontSize: 16)),
                ),
              )
            else
              Expanded(
                child: ListView(
                  children: records.map((r) => _recordCard(c, r)).toList(),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// 判断血压状态：偏高 / 偏低 / 正常（仅作提示）。
  String _status(HealthRecord r) {
    if (r.systolic >= 140 || r.diastolic >= 90) return '偏高';
    if (r.systolic < 90 || r.diastolic < 60) return '偏低';
    return '正常';
  }

  Widget _recordCard(AppColors c, HealthRecord r) {
    final status = _status(r);
    final Color statusColor = status == '正常'
        ? Colors.green
        : (status == '偏高' ? Colors.redAccent : Colors.orange);
    return Card(
      color: c.card,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('${r.date}  ${r.time}',
                    style: TextStyle(color: c.subText, fontSize: 14)),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(status,
                      style: TextStyle(color: statusColor, fontSize: 14)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text('${r.systolic}/${r.diastolic}',
                    style: TextStyle(
                        color: c.text,
                        fontSize: 30,
                        fontWeight: FontWeight.bold)),
                const SizedBox(width: 8),
                Text('mmHg', style: TextStyle(color: c.hint, fontSize: 14)),
                if (r.heartRate > 0) ...[
                  const SizedBox(width: 20),
                  const Icon(Icons.favorite, color: Colors.redAccent, size: 18),
                  const SizedBox(width: 4),
                  Text('${r.heartRate} 次/分',
                      style: TextStyle(color: c.subText, fontSize: 16)),
                ],
              ],
            ),
            if (r.note.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(r.note, style: TextStyle(color: c.subText, fontSize: 15)),
            ],
            if (status != '正常') ...[
              const SizedBox(height: 8),
              Text('该数值与日常差异较大，如有不适请及时就医或咨询医生。',
                  style: TextStyle(color: statusColor, fontSize: 13)),
            ],
          ],
        ),
      ),
    );
  }
}

// ------------------------- 健康记录录入表单 -------------------------

/// 录入一条血压 / 心率记录。
class HealthRecordFormPage extends StatefulWidget {
  final String ownerPhone;
  const HealthRecordFormPage({super.key, required this.ownerPhone});

  @override
  State<HealthRecordFormPage> createState() => _HealthRecordFormPageState();
}

class _HealthRecordFormPageState extends State<HealthRecordFormPage> {
  final _api = ApiService.instance;
  final _systolicCtrl = TextEditingController(); // 高压
  final _diastolicCtrl = TextEditingController(); // 低压
  final _heartCtrl = TextEditingController(); // 心率（选填）
  final _noteCtrl = TextEditingController();

  @override
  void dispose() {
    _systolicCtrl.dispose();
    _diastolicCtrl.dispose();
    _heartCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  String _today() {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  String _nowTime() {
    final n = DateTime.now();
    return '${n.hour.toString().padLeft(2, '0')}:${n.minute.toString().padLeft(2, '0')}';
  }

  /// 保存记录：做基础数字与范围校验。
  Future<void> _save() async {
    final sys = int.tryParse(_systolicCtrl.text.trim());
    final dia = int.tryParse(_diastolicCtrl.text.trim());
    final hr = int.tryParse(_heartCtrl.text.trim());

    if (sys == null || dia == null) {
      _toast('请填写高压和低压（数字）');
      return;
    }
    if (sys < 60 || sys > 260 || dia < 30 || dia > 150) {
      _toast('血压数值范围看起来不对，请核对');
      return;
    }
    if (hr != null && (hr < 30 || hr > 200)) {
      _toast('心率数值范围看起来不对，请核对');
      return;
    }

    final record = HealthRecord(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      ownerPhone: widget.ownerPhone,
      date: _today(),
      time: _nowTime(),
      systolic: sys,
      diastolic: dia,
      heartRate: hr ?? 0,
      note: _noteCtrl.text.trim(),
    );
    await _api.addHealthRecord(record);
    if (!mounted) return;
    Navigator.pop(context);
    _toast('健康记录已保存 ✓');
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors(Theme.of(context).brightness == Brightness.dark);
    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(
        backgroundColor: c.background,
        iconTheme: IconThemeData(color: c.text),
        title: Text('记录血压', style: TextStyle(color: c.text)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('高压（收缩压）', style: TextStyle(color: c.subText, fontSize: 16)),
            const SizedBox(height: 8),
            TextField(
              controller: _systolicCtrl,
              keyboardType: TextInputType.number,
              style: TextStyle(color: c.text, fontSize: 22),
              decoration: InputDecoration(
                hintText: '如 120',
                hintStyle: TextStyle(color: c.hint),
                enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: c.divider)),
              ),
            ),
            const SizedBox(height: 16),
            Text('低压（舒张压）', style: TextStyle(color: c.subText, fontSize: 16)),
            const SizedBox(height: 8),
            TextField(
              controller: _diastolicCtrl,
              keyboardType: TextInputType.number,
              style: TextStyle(color: c.text, fontSize: 22),
              decoration: InputDecoration(
                hintText: '如 80',
                hintStyle: TextStyle(color: c.hint),
                enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: c.divider)),
              ),
            ),
            const SizedBox(height: 16),
            Text('心率（选填）', style: TextStyle(color: c.subText, fontSize: 16)),
            const SizedBox(height: 8),
            TextField(
              controller: _heartCtrl,
              keyboardType: TextInputType.number,
              style: TextStyle(color: c.text, fontSize: 22),
              decoration: InputDecoration(
                hintText: '如 75',
                hintStyle: TextStyle(color: c.hint),
                enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: c.divider)),
              ),
            ),
            const SizedBox(height: 16),
            Text('备注（选填）', style: TextStyle(color: c.subText, fontSize: 16)),
            const SizedBox(height: 8),
            TextField(
              controller: _noteCtrl,
              maxLines: 2,
              style: TextStyle(color: c.text, fontSize: 18),
              decoration: InputDecoration(
                hintText: '如：饭后、头晕时测量',
                hintStyle: TextStyle(color: c.hint),
                enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: c.divider)),
              ),
            ),
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2E9E5B)),
                onPressed: _save,
                child: const Text('保存记录',
                    style: TextStyle(fontSize: 20, color: Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
