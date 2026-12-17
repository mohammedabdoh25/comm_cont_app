import 'dart:io';
import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../database/db_helper.dart';
import '../models/models.dart';
import '../utils/excel_importer.dart';
import '../utils/pdf_generator.dart';

class StudentsScreen extends StatefulWidget {
  const StudentsScreen({super.key});

  @override
  State<StudentsScreen> createState() => _StudentsScreenState();
}

class _StudentsScreenState extends State<StudentsScreen> {
  List<Student> _students = [];
  String _selectedGrade = 'الكل';
  String _searchQuery = '';
  double _defaultFee = 1000.0;
  bool _isImporting = false;

  @override
  void initState() {
    super.initState();
    _initScreen();
  }

  Future<void> _initScreen() async {
    final settings = await PdfGenerator.loadSettings();
    _defaultFee = settings.defaultFee;
    await _loadStudents();
  }

  Future<void> _loadStudents() async {
    final list = await DBHelper.instance.getStudents(
      grade: _selectedGrade,
      query: _searchQuery,
    );
    if (!mounted) return;
    setState(() => _students = list);
  }

  Future<void> _importFromExcel() async {
    if (_isImporting) return;
    setState(() => _isImporting = true);

    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx'],
      );

      if (picked == null || picked.files.isEmpty) {
        if (mounted) setState(() => _isImporting = false);
        return;
      }

      final file = picked.files.first;
      List<int>? bytes = file.bytes;
      if (bytes == null && file.path != null) {
        bytes = await File(file.path!).readAsBytes();
      }

      if (bytes == null || bytes.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تعذر قراءة ملف الإكسل المختار')),
          );
        }
        return;
      }

      final excel = Excel.decodeBytes(bytes);
      if (excel.tables.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('ملف الإكسل لا يحتوي على أوراق عمل')),
          );
        }
        return;
      }

      final sheet = excel.tables[excel.tables.keys.first];
      if (sheet == null || sheet.rows.length <= 1) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('لا توجد بيانات طلاب في ملف الإكسل')),
          );
        }
        return;
      }

      final parsedStudents = await ExcelImporter.extractStudentsFromBytes(
        bytes,
        defaultFee: _defaultFee,
      );

      if (parsedStudents.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('لم يتم العثور على أسماء صالحة للاستيراد')),
          );
        }
        return;
      }

      final inserted = await DBHelper.instance.insertStudentsBatch(parsedStudents);
      await _loadStudents();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم استيراد $inserted طالب/ة بنجاح')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('فشل الاستيراد: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isImporting = false);
    }
  }

  Future<void> _showStudentDialog({Student? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final sectionCtrl = TextEditingController(text: existing?.section ?? 'أ');
    final amountCtrl = TextEditingController(
      text: (existing?.requiredAmount ?? _defaultFee).toStringAsFixed(0),
    );
    final reasonCtrl = TextEditingController(text: existing?.exemptReason ?? '');
    String grade = existing?.grade ?? kSchoolGrades.first;
    bool isExempt = existing?.isExempt ?? false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'إضافة طالب/ة' : 'تعديل بيانات طالب/ة'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'اسم الطالب/ة الرباعي',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: kSchoolGrades.contains(grade) ? grade : kSchoolGrades.first,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'الصف الدراسي',
                    border: OutlineInputBorder(),
                  ),
                  items: kSchoolGrades
                      .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                      .toList(),
                  onChanged: (v) => setDialogState(() => grade = v ?? grade),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: sectionCtrl,
                  decoration: const InputDecoration(
                    labelText: 'الشعبة (أ، ب، ج...)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: amountCtrl,
                  enabled: !isExempt,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'المبلغ المقرر',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  title: const Text('طالب معفي من المساهمة'),
                  value: isExempt,
                  onChanged: (v) => setDialogState(() => isExempt = v),
                ),
                if (isExempt)
                  TextField(
                    controller: reasonCtrl,
                    decoration: const InputDecoration(
                      labelText: 'سبب الإعفاء (يتيم، معسر...)',
                      border: OutlineInputBorder(),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                final reqAmount = isExempt
                    ? 0.0
                    : (double.tryParse(amountCtrl.text.trim()) ?? _defaultFee);

                final student = Student(
                  id: existing?.id,
                  name: name,
                  grade: grade,
                  section: sectionCtrl.text.trim().isEmpty
                      ? 'أ'
                      : sectionCtrl.text.trim(),
                  requiredAmount: reqAmount,
                  isExempt: isExempt,
                  exemptReason: isExempt ? reasonCtrl.text.trim() : null,
                );

                if (existing == null) {
                  await DBHelper.instance.insertStudent(student);
                } else {
                  await DBHelper.instance.updateStudent(student);
                }
                if (ctx.mounted) Navigator.pop(ctx);
                await _loadStudents();
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('سجل الطلاب'),
        actions: [
          IconButton(
            icon: _isImporting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.upload_file),
            tooltip: 'استيراد من Excel (.xlsx)',
            onPressed: _isImporting ? null : _importFromExcel,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showStudentDialog(),
        child: const Icon(Icons.person_add),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                TextField(
                  decoration: const InputDecoration(
                    hintText: 'بحث باسم الطالب/ة...',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (v) {
                    _searchQuery = v.trim();
                    _loadStudents();
                  },
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: _selectedGrade,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'تصفية حسب الصف',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: ['الكل', ...kSchoolGrades]
                      .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                      .toList(),
                  onChanged: (v) {
                    _selectedGrade = v ?? 'الكل';
                    _loadStudents();
                  },
                ),
              ],
            ),
          ),
          Expanded(
            child: _students.isEmpty
                ? const Center(child: Text('لا توجد بيانات طلاب مسجلة'))
                : ListView.builder(
                    itemCount: _students.length,
                    itemBuilder: (context, index) {
                      final s = _students[index];
                      return Card(
                        margin: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                        child: ListTile(
                          leading: CircleAvatar(
                            child: Text('${index + 1}'),
                          ),
                          title: Text(s.name),
                          subtitle: Text(
                            '${s.grade} (${s.section}) • '
                            '${s.isExempt ? 'معفي (${s.exemptReason ?? ''})' : 'المقرر: ${s.requiredAmount.toStringAsFixed(0)}'}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.edit, color: Colors.teal),
                                onPressed: () => _showStudentDialog(existing: s),
                              ),
                              IconButton(
                                icon:
                                    const Icon(Icons.delete, color: Colors.red),
                                onPressed: () async {
                                  if (s.id != null) {
                                    await DBHelper.instance
                                        .deleteStudent(s.id!);
                                    await _loadStudents();
                                  }
                                },
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
