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
  List<Student> _filteredStudents = [];
  List<dynamic> _recentPayments = [];
  List<RowMap> _existingMonthPayments = [];

  Student? _selectedStudent;
  bool _showSuggestions = false;

  final _studentSearchCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  String _selectedMonth = DateFormat('yyyy-MM').format(DateTime.now());

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _studentSearchCtrl.dispose();
    _amountCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final studs = await DBHelper.instance.getStudents();
    final pays = await DBHelper.instance.getPaymentsWithStudents();
    if (!mounted) return;
    final nonExempt = studs.where((s) => !s.isExempt).toList();
    setState(() {
      _students = nonExempt;
      _filteredStudents = _filterStudents(_studentSearchCtrl.text, nonExempt);
      _recentPayments = List.from(pays);
    });
  }

  List<Student> _filterStudents(String query, List<Student> source) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return source;
    return source.where((s) {
      final nameMatch = s.name.toLowerCase().contains(q);
      final gradeMatch = s.grade.toLowerCase().contains(q);
      final sectionMatch = s.section.toLowerCase().contains(q);
      return nameMatch || gradeMatch || sectionMatch;
    }).toList();
  }

  Future<void> _checkDuplicatePaymentForMonth({
    required Student student,
    required String month,
    required bool showBanner,
  }) async {
    if (student.id == null || month.trim().isEmpty) {
      setState(() => _existingMonthPayments = []);
      return;
    }

    final previous = await DBHelper.instance.getPaymentsForStudentInMonth(
      student.id!,
      month.trim(),
    );
    if (!mounted) return;

    setState(() => _existingMonthPayments = previous);

    if (previous.isNotEmpty && showBanner) {
      final lastPay = previous.first;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.orange.shade800,
          duration: const Duration(seconds: 4),
          content: Text(
            'تنبيه: الطالب (${student.name}) قام بالتسديد سابقاً لشهر ${month.trim()} '
            '(المبلغ: ${lastPay['amountPaid']} • الإشعار: ${lastPay['receiptNumber']})',
          ),
        ),
      );
    }
  }

  void _onSearchChanged(String value) {
    setState(() {
      _filteredStudents = _filterStudents(value, _students);
      _showSuggestions = true;
      if (_selectedStudent != null &&
          value.trim() != _selectedStudent!.name.trim()) {
        _selectedStudent = null;
        _existingMonthPayments = [];
      }
    });
  }

  Future<void> _selectStudent(Student student) async {
    setState(() {
      _selectedStudent = student;
      _studentSearchCtrl.text = student.name;
      _amountCtrl.text = student.requiredAmount.toStringAsFixed(0);
      _showSuggestions = false;
    });
    FocusScope.of(context).unfocus();
    await _checkDuplicatePaymentForMonth(
      student: student,
      month: _selectedMonth,
      showBanner: true,
    );
  }

  Future<bool> _confirmDuplicateIfAny(Student student, String month) async {
    final previous = await DBHelper.instance.getPaymentsForStudentInMonth(
      student.id!,
      month.trim(),
    );
    if (!mounted) return false;
    setState(() => _existingMonthPayments = previous);

    if (previous.isEmpty) return true;

    final lastPay = previous.first;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.warning_amber_rounded,
            color: Colors.orange, size: 36),
        title: const Text('تنبيه: تم التسديد مسبقاً'),
        content: Text(
          'الطالب/ة (${student.name}) قام بالتسديد سابقاً لهذا الشهر (${month.trim()}).\n\n'
          '• آخر مبلغ مدفوع: ${lastPay['amountPaid']}\n'
          '• رقم الإشعار: ${lastPay['receiptNumber']}\n'
          '• تاريخ السداد: ${lastPay['paymentDate']}\n\n'
          'هل ترغب في تسجيل دفعة إضافية لهذا الشهر أم إلغاء العملية؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.orange.shade800),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('تسجيل دفعة إضافية'),
          ),
        ],
      ),
    );

    return confirmed ?? false;
  }

  Future<void> _recordPayment() async {
    if (_selectedStudent == null || _amountCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى اختيار الطالب وإدخال المبلغ المدفوع')),
      );
      return;
    }

    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى إدخال مبلغ صحيح أكبر من صفر')),
      );
      return;
    }

    final monthClean = _selectedMonth.trim();
    if (monthClean.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى تحديد الشهر (YYYY-MM)')),
      );
      return;
    }

    final studentToPay = _selectedStudent!;
    final canProceed = await _confirmDuplicateIfAny(studentToPay, monthClean);
    if (!canProceed) return;

    final now = DateTime.now();
    final receiptNo =
        'REC-${now.millisecondsSinceEpoch.toString().substring(7)}';
    final dateStr = DateFormat('yyyy-MM-dd').format(now);

    final payment = Payment(
      studentId: studentToPay.id!,
      receiptNumber: receiptNo,
      amountPaid: amount,
      month: monthClean,
      paymentDate: dateStr,
      notes: _notesCtrl.text.trim(),
    );

    await DBHelper.instance.insertPayment(payment);

    _studentSearchCtrl.clear();
    _amountCtrl.clear();
    _notesCtrl.clear();
    setState(() {
      _selectedStudent = null;
      _existingMonthPayments = [];
      _showSuggestions = false;
      _filteredStudents = List.from(_students);
    });

    await _loadData();

    await PdfGenerator.printPaymentReceipt(
        student: studentToPay, payment: payment);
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

                  // كومبو بحث بالكتابة عن الطالب
                  TextField(
                    controller: _studentSearchCtrl,
                    decoration: InputDecoration(
                      labelText: 'ابحث واختر الطالب بالاسم...',
                      hintText: 'اكتب اسم الطالب للبحث',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _studentSearchCtrl.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _studentSearchCtrl.clear();
                                setState(() {
                                  _selectedStudent = null;
                                  _existingMonthPayments = [];
                                  _filteredStudents = List.from(_students);
                                  _showSuggestions = true;
                                });
                              },
                            )
                          : IconButton(
                              icon: Icon(
                                _showSuggestions
                                    ? Icons.arrow_drop_up
                                    : Icons.arrow_drop_down,
                              ),
                              onPressed: () {
                                setState(() {
                                  _filteredStudents = _filterStudents(
                                      _studentSearchCtrl.text, _students);
                                  _showSuggestions = !_showSuggestions;
                                });
                              },
                            ),
                      border: const OutlineInputBorder(),
                    ),
                    onTap: () {
                      setState(() {
                        _filteredStudents =
                            _filterStudents(_studentSearchCtrl.text, _students);
                        _showSuggestions = true;
                      });
                    },
                    onChanged: _onSearchChanged,
                  ),

                  if (_showSuggestions)
                    Container(
                      constraints: const BoxConstraints(maxHeight: 200),
                      margin: const EdgeInsets.only(top: 4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border.all(color: Colors.teal.shade300),
                        borderRadius: BorderRadius.circular(8),
                        boxShadow: const [
                          BoxShadow(color: Colors.black12, blurRadius: 4),
                        ],
                      ),
                      child: _filteredStudents.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: Text('لا يوجد طالب مطابق للاسم المدخل'),
                            )
                          : ListView.builder(
                              shrinkWrap: true,
                              itemCount: _filteredStudents.length,
                              itemBuilder: (context, index) {
                                final s = _filteredStudents[index];
                                return ListTile(
                                  dense: true,
                                  title: Text(
                                    s.name,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold),
                                  ),
                                  subtitle: Text(
                                    '${s.grade} (${s.section}) • المقرر: ${s.requiredAmount.toStringAsFixed(0)}',
                                  ),
                                  onTap: () => _selectStudent(s),
                                );
                              },
                            ),
                    ),

                  if (_selectedStudent != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.teal.shade50,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'المختار: ${_selectedStudent!.name} — ${_selectedStudent!.grade} (${_selectedStudent!.section}) • المقرر: ${_selectedStudent!.requiredAmount.toStringAsFixed(0)}',
                        style: TextStyle(
                          color: Colors.teal.shade900,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],

                  if (_existingMonthPayments.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade50,
                        border: Border.all(color: Colors.orange.shade400),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.info_outline,
                              color: Colors.orange.shade800),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'قام بالتسديد سابقاً لهذا الشهر ($_selectedMonth) '
                              '(${_existingMonthPayments.length} دفعة، آخرها: ${_existingMonthPayments.first['amountPaid']} بتاريخ ${_existingMonthPayments.first['paymentDate']})',
                              style: TextStyle(
                                color: Colors.orange.shade900,
                                fontWeight: FontWeight.bold,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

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
                          onChanged: (v) async {
                            _selectedMonth = v;
                            if (_selectedStudent != null) {
                              await _checkDuplicatePaymentForMonth(
                                student: _selectedStudent!,
                                month: _selectedMonth,
                                showBanner: true,
                              );
                            }
                          },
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
