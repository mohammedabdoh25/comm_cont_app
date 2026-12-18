import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../database/db_helper.dart';
import '../models/models.dart';
import '../utils/pdf_generator.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  String _selectedGrade = 'الكل';
  String _selectedMonth = DateFormat('yyyy-MM').format(DateTime.now());
  bool _allMonths = false;
  List<dynamic> _summaryRows = [];
  Timer? _monthDebounce;

  @override
  void initState() {
    super.initState();
    _loadReportData();
  }

  @override
  void dispose() {
    _monthDebounce?.cancel();
    super.dispose();
  }

  Future<void> _loadReportData() async {
    final rows = await DBHelper.instance.getFinancialSummary(
      grade: _selectedGrade,
      month: _allMonths ? 'الكل' : _selectedMonth,
    );
    if (!mounted) return;
    setState(() => _summaryRows = List.from(rows));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('التقارير المحاسبية والتلخيصية'),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            tooltip: 'تصدير PDF',
            onPressed: () async {
              final period =
                  _allMonths ? 'كافة الأشهر' : 'شهر $_selectedMonth';
              await PdfGenerator.printSummaryReport(
                reportTitle:
                    'كشف المساهمة المجتمعية - الصف: $_selectedGrade ($period)',
                rows: _summaryRows,
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _selectedGrade,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'الصف الدراسي',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: ['الكل', ...kSchoolGrades]
                            .map((g) => DropdownMenuItem(
                                  value: g,
                                  child: Text(g, overflow: TextOverflow.ellipsis),
                                ))
                            .toList(),
                        onChanged: (v) {
                          _selectedGrade = v!;
                          _loadReportData();
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextFormField(
                        initialValue: _selectedMonth,
                        enabled: !_allMonths,
                        decoration: const InputDecoration(
                          labelText: 'الشهر (YYYY-MM)',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        onChanged: (v) {
                          _selectedMonth = v;
                          _monthDebounce?.cancel();
                          _monthDebounce = Timer(
                            const Duration(milliseconds: 300),
                            _loadReportData,
                          );
                        },
                      ),
                    ),
                  ],
                ),
                CheckboxListTile(
                  title: const Text(
                    'عرض الإجمالي التراكمي لكافة الأشهر (على مستوى الطالب/المدرسة)',
                  ),
                  value: _allMonths,
                  dense: true,
                  onChanged: (v) {
                    setState(() => _allMonths = v ?? false);
                    _loadReportData();
                  },
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SingleChildScrollView(
                child: DataTable(
                  headingRowColor: WidgetStateProperty.all(Colors.teal.shade50),
                  columns: const [
                    DataColumn(label: Text('اسم الطالب')),
                    DataColumn(label: Text('الصف')),
                    DataColumn(label: Text('المقرر')),
                    DataColumn(label: Text('المدفوع')),
                    DataColumn(label: Text('المتبقي')),
                    DataColumn(label: Text('الحالة')),
                  ],
                  rows: _summaryRows.map((raw) {
                    final r = Map<String, dynamic>.from(raw as Map);
                    final bool isExempt = r['isExempt'] == 1;
                    final double req =
                        isExempt ? 0 : (r['requiredAmount'] as num).toDouble();
                    final double paid = (r['totalPaid'] as num).toDouble();
                    final double rem =
                        isExempt ? 0 : (req - paid).clamp(0, double.infinity);

                    String status = isExempt
                        ? 'معفي'
                        : (paid >= req
                            ? 'مسدد'
                            : (paid > 0 ? 'جزئي' : 'لم يدفع'));
                    Color badgeColor = isExempt
                        ? Colors.orange
                        : (paid >= req ? Colors.green : Colors.red);

                    return DataRow(cells: [
                      DataCell(Text('${r['name'] ?? ''}')),
                      DataCell(
                          Text('${r['grade'] ?? ''} (${r['section'] ?? ''})')),
                      DataCell(Text(req.toStringAsFixed(0))),
                      DataCell(Text(paid.toStringAsFixed(0))),
                      DataCell(Text(rem.toStringAsFixed(0))),
                      DataCell(Text(
                        status,
                        style: TextStyle(
                            color: badgeColor, fontWeight: FontWeight.bold),
                      )),
                    ]);
                  }).toList(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
