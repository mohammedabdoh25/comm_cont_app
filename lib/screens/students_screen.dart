import 'package:flutter/material.dart';
import '../database/db_helper.dart';
import '../models/models.dart';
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

  @override
  void initState() {
    super.initState();
    _refreshStudents();
  }

  Future<void> _refreshStudents() async {
    final data = await DBHelper.instance.getStudents(
      grade: _selectedGrade,
      query: _searchQuery,
    );
    setState(() => _students = data);
  }

  Future<void> _showStudentDialog([Student? student]) async {
    final settings = await PdfGenerator.loadSettings();
    final nameCtrl = TextEditingController(text: student?.name ?? '');
    final sectionCtrl = TextEditingController(text: student?.section ?? 'أ');
    final feeCtrl = TextEditingController(
        text: (student?.requiredAmount ?? settings.defaultFee).toStringAsFixed(0));
    final reasonCtrl = TextEditingController(text: student?.exemptReason ?? '');
    String grade = student?.grade ?? kSchoolGrades.first;
    bool isExempt = student?.isExempt ?? false;

    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(student == null ? 'إضافة طالب جديد' : 'تعديل بيانات الطالب'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'اسم الطالب الرباعي', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: grade,
                  decoration: const InputDecoration(labelText: 'الصف الدراسي', border: OutlineInputBorder()),
                  items: kSchoolGrades.map((g) => DropdownMenuItem(value: g, child: Text(g))).toList(),
                  onChanged: (v) => setDialogState(() => grade = v!),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: sectionCtrl,
                        decoration: const InputDecoration(labelText: 'الشعبة', border: OutlineInputBorder()),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: feeCtrl,
                        enabled: !isExempt,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'المبلغ المقرر', border: OutlineInputBorder()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  title: const Text('طالب معفي من المساهمة'),
                  value: isExempt,
                  onChanged: (val) => setDialogState(() => isExempt = val),
                ),
                if (isExempt)
                  TextField(
                    controller: reasonCtrl,
                    decoration: const InputDecoration(labelText: 'سبب الإعفاء (يتيم / معسر...)', border: OutlineInputBorder()),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                final newStudent = Student(
                  id: student?.id,
                  name: nameCtrl.text.trim(),
                  grade: grade,
                  section: sectionCtrl.text.trim().isEmpty ? 'أ' : sectionCtrl.text.trim(),
                  requiredAmount: isExempt ? 0 : (double.tryParse(feeCtrl.text) ?? 0),
                  isExempt: isExempt,
                  exemptReason: isExempt ? reasonCtrl.text.trim() : null,
                );
                if (student == null) {
                  await DBHelper.instance.insertStudent(newStudent);
                } else {
                  await DBHelper.instance.updateStudent(newStudent);
                }
                if (ctx.mounted) Navigator.pop(ctx);
                _refreshStudents();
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
      appBar: AppBar(title: const Text('سجل الطلاب والرسوم المقررة')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showStudentDialog(),
        icon: const Icon(Icons.person_add),
        label: const Text('إضافة طالب'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: 'بحث باسم الطالب...',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (v) {
                      _searchQuery = v;
                      _refreshStudents();
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<String>(
                    value: _selectedGrade,
                    isExpanded: true,
                    decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
                    items: ['الكل', ...kSchoolGrades]
                        .map((g) => DropdownMenuItem(value: g, child: Text(g, overflow: TextOverflow.ellipsis)))
                        .toList(),
                    onChanged: (v) {
                      _selectedGrade = v!;
                      _refreshStudents();
                    },
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: _students.length,
              itemBuilder: (ctx, i) {
                final s = _students[i];
                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: s.isExempt ? Colors.orange.shade100 : Colors.teal.shade100,
                      child: Icon(s.isExempt ? Icons.volunteer_activism : Icons.person,
                          color: s.isExempt ? Colors.orange.shade800 : Colors.teal.shade800),
                    ),
                    title: Text(s.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text('${s.grade} (${s.section}) • ${s.isExempt ? "معفي (${s.exemptReason ?? ''})" : "المقرر: ${s.requiredAmount.toStringAsFixed(0)}"}'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(icon: const Icon(Icons.edit, color: Colors.blue), onPressed: () => _showStudentDialog(s)),
                        IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () async {
                            await DBHelper.instance.deleteStudent(s.id!);
                            _refreshStudents();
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

