import 'package:flutter/material.dart';
import '../database/db_helper.dart';
import '../utils/pdf_generator.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  double totalRequired = 0;
  double totalPaid = 0;
  int totalStudents = 0;
  int exemptStudents = 0;
  String currency = 'ريال';

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    final settings = await PdfGenerator.loadSettings();
    final data = await DBHelper.instance.getFinancialSummary();
    double req = 0, paid = 0;
    int exempt = 0;

    for (var row in data) {
      if (row['isExempt'] == 1) {
        exempt++;
      } else {
        req += (row['requiredAmount'] as num).toDouble();
      }
      paid += (row['totalPaid'] as num).toDouble();
    }

    if (mounted) {
      setState(() {
        currency = settings.currency;
        totalStudents = data.length;
        exemptStudents = exempt;
        totalRequired = req;
        totalPaid = paid;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final double remaining = (totalRequired - totalPaid).clamp(0, double.infinity);
    final double percentage = totalRequired > 0 ? (totalPaid / totalRequired) : 0;

    return Scaffold(
      appBar: AppBar(title: const Text('لوحة متابعة المساهمة المجتمعية')),
      body: RefreshIndicator(
        onRefresh: _loadStats,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              elevation: 3,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              color: const Color(0xFF004D40),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Text('نسبة التحصيل الإجمالية للمدرسة',
                        style: TextStyle(color: Colors.white70, fontSize: 16)),
                    const SizedBox(height: 12),
                    Text('${(percentage * 100).toStringAsFixed(1)}%',
                        style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    LinearProgressIndicator(
                      value: percentage.clamp(0.0, 1.0),
                      minHeight: 10,
                      borderRadius: BorderRadius.circular(8),
                      backgroundColor: Colors.white24,
                      color: Colors.amberAccent,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.35,
              children: [
                _statCard('إجمالي المحصل', '${totalPaid.toStringAsFixed(0)} $currency', Icons.check_circle, Colors.green),
                _statCard('المتبقي للتحصيل', '${remaining.toStringAsFixed(0)} $currency', Icons.pending_actions, Colors.redAccent),
                _statCard('إجمالي الطلاب', '$totalStudents طالب', Icons.school, Colors.blue),
                _statCard('الطلاب المعفيين', '$exemptStudents معفي', Icons.volunteer_activism, Colors.orange),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _statCard(String title, String value, IconData icon, Color color) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 30),
            const SizedBox(height: 8),
            Text(title, style: const TextStyle(fontSize: 13, color: Colors.black54)),
            const SizedBox(height: 4),
            Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color)),
          ],
        ),
      ),
    );
  }
}
