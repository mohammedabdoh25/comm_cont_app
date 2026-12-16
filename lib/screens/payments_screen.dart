import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../database/db_helper.dart';
import '../models/models.dart';
import '../utils/pdf_generator.dart';

class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({super.key});

  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> {
  List<Student> _students = [];
  List<dynamic> _recentPayments = [];
  Student? _selectedStudent;
  final _amountCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  String _selectedMonth = DateFormat('yyyy-MM').format(DateTime.now());

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final studs = await DBHelper.instance.getStudents();
    final pays = await DBHelper.instance.getPaymentsWithStudents();
    setState(() {
      _students = studs.where((s) => !s.isExempt).toList();
      _recentPayments = List.from(pays);
    });
  }

  Future<void> _recordPayment() async {
    if (_selectedStudent == null || _amountCtrl.text.isEmpty) return;
    final amount = double.tryParse(_amountCtrl.text) ?? 0;
    if (amount <= 0) return;

    final now = DateTime.now();
    final receiptNo =
        'REC-${now.millisecondsSinceEpoch.toString().substring(7)}';
    final dateStr = DateFormat('yyyy-MM-dd').format(now);

    final payment = Payment(
      studentId: _selectedStudent!.id!,
      receiptNumber: receiptNo,
      amountPaid: amount,
      month: _selectedMonth,
      paymentDate: dateStr,
      notes: _notesCtrl.text.trim(),
    );

    await DBHelper.instance.insertPayment(payment);
    final paidStudent = _selectedStudent!;

    _amountCtrl.clear();
    _notesCtrl.clear();
    setState(() => _selectedStudent = null);
    await _loadData();

    // إصدار إشعار الدفع PDF مباشرة
    await PdfGenerator.printPaymentReceipt(
        student: paidStudent, payment: payment);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('تحصيل المساهمة وإصدار الإشعار')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            elevation: 3,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('تسجيل سند قبض جديد',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<Student>(
                    value: _selectedStudent,
                    isExpanded: true,
                    decoration: const InputDecoration(
                        labelText: 'اختر الطالب (غير المعفيين)',
                        border: OutlineInputBorder()),
                    items: _students.map((s) {
                      return DropdownMenuItem(
                        value: s,
                        child: Text(
                            '${s.name} - ${s.grade} (المقرر: ${s.requiredAmount.toStringAsFixed(0)})'),
                      );
                    }).toList(),
                    onChanged: (s) {
                      setState(() {
                        _selectedStudent = s;
                        if (s != null) {
                          _amountCtrl.text = s.requiredAmount.toStringAsFixed(0);
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _amountCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                              labelText: 'المبلغ المدفوع',
                              border: OutlineInputBorder()),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          initialValue: _selectedMonth,
                          decoration: const InputDecoration(
                              labelText: 'الشهر (YYYY-MM)',
                              border: OutlineInputBorder()),
                          onChanged: (v) => _selectedMonth = v,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _notesCtrl,
                    decoration: const InputDecoration(
                        labelText: 'ملاحظات (اختياري)',
                        border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _recordPayment,
                    icon: const Icon(Icons.receipt_long),
                    label: const Text('حفظ الدفعة وإصدار إشعار PDF'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text('أحدث الإشعارات الصادرة',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          ..._recentPayments.map((raw) {
            final p = Map<String, dynamic>.from(raw as Map);
            return Card(
              child: ListTile(
                leading: const Icon(Icons.receipt, color: Colors.teal),
                title: Text('${p['studentName']} (${p['receiptNumber']})'),
                subtitle: Text(
                    'المبلغ: ${p['amountPaid']} • شهر: ${p['month']} • التاريخ: ${p['paymentDate']}'),
                trailing: IconButton(
                  icon: const Icon(Icons.print, color: Colors.indigo),
                  onPressed: () async {
                    final st = Student(
                      id: p['studentId'],
                      name: p['studentName'],
                      grade: p['studentGrade'],
                      section: p['studentSection'],
                      requiredAmount: (p['amountPaid'] as num).toDouble(),
                    );
                    final pay = Payment.fromMap(p);
                    await PdfGenerator.printPaymentReceipt(
                        student: st, payment: pay);
                  },
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
