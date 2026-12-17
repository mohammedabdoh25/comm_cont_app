import 'dart:io';
import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import '../models/models.dart';

class ExcelImportResult {
  final int importedCount;
  final int skippedCount;
  final String? errorMessage;

  const ExcelImportResult({
    required this.importedCount,
    required this.skippedCount,
    this.errorMessage,
  });
}

class ExcelImporter {
  static String _cellToString(Data? cell) {
    if (cell == null || cell.value == null) return '';
    final val = cell.value;
    if (val is TextCellValue) {
      return val.value.toString().trim();
    } else if (val is IntCellValue) {
      return val.value.toString();
    } else if (val is DoubleCellValue) {
      return val.value.toString();
    } else if (val is BoolCellValue) {
      return val.value ? 'true' : 'false';
    } else {
      return val.toString().trim();
    }
  }

  static double? _cellToDouble(Data? cell) {
    if (cell == null || cell.value == null) return null;
    final val = cell.value;
    if (val is DoubleCellValue) return val.value;
    if (val is IntCellValue) return val.value.toDouble();
    final cleaned = _cellToString(cell).replaceAll(',', '').trim();
    if (cleaned.isEmpty) return null;
    return double.tryParse(cleaned);
  }

  static bool _parseExempt(String raw) {
    final v = raw.trim().toLowerCase();
    return v == '1' ||
        v == 'true' ||
        v == 'yes' ||
        v == 'نعم' ||
        v == 'معفي' ||
        v == 'إعفاء';
  }

  static Future<ExcelImportResult?> pickAndParseStudents({
    required double defaultFee,
  }) async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['xlsx'],
    );

    if (picked == null || picked.files.isEmpty) {
      return null;
    }

    final file = picked.files.first;
    List<int>? bytes = file.bytes;

    if (bytes == null && file.path != null) {
      bytes = await File(file.path!).readAsBytes();
    }

    if (bytes == null || bytes.isEmpty) {
      return const ExcelImportResult(
        importedCount: 0,
        skippedCount: 0,
        errorMessage: 'تعذر قراءة محتوى ملف الإكسل المختار.',
      );
    }

    try {
      final excel = Excel.decodeBytes(bytes);
      if (excel.tables.isEmpty) {
        return const ExcelImportResult(
          importedCount: 0,
          skippedCount: 0,
          errorMessage: 'ملف الإكسل لا يحتوي على أي أوراق عمل.',
        );
      }

      final firstSheetName = excel.tables.keys.first;
      final sheet = excel.tables[firstSheetName];
      if (sheet == null || sheet.rows.length <= 1) {
        return const ExcelImportResult(
          importedCount: 0,
          skippedCount: 0,
          errorMessage: 'ورقة العمل فارغة أو تحتوي على صف العناوين فقط.',
        );
      }

      final List<Student> students = [];
      int skipped = 0;

      // تخطي الصف الأول (العناوين) والبدء من الصف الثاني
      for (int i = 1; i < sheet.rows.length; i++) {
        final row = sheet.rows[i];
        final name = row.isNotEmpty ? _cellToString(row[0]) : '';
        if (name.isEmpty) {
          skipped++;
          continue;
        }

        final rawGrade = row.length > 1 ? _cellToString(row[1]) : '';
        final grade = kSchoolGrades.contains(rawGrade)
            ? rawGrade
            : (rawGrade.isNotEmpty ? rawGrade : kSchoolGrades.first);

        final rawSection = row.length > 2 ? _cellToString(row[2]) : '';
        final section = rawSection.isNotEmpty ? rawSection : 'أ';

        final parsedAmount = row.length > 3 ? _cellToDouble(row[3]) : null;
        final requiredAmount = parsedAmount ?? defaultFee;

        final rawExempt = row.length > 4 ? _cellToString(row[4]) : '';
        final isExempt = _parseExempt(rawExempt);

        final rawReason = row.length > 5 ? _cellToString(row[5]) : '';
        final exemptReason = isExempt
            ? (rawReason.isNotEmpty ? rawReason : 'معفى')
            : (rawReason.isNotEmpty ? rawReason : null);

        students.add(
          Student(
            name: name,
            grade: grade,
            section: section,
            requiredAmount: isExempt ? 0 : requiredAmount,
            isExempt: isExempt,
            exemptReason: exemptReason,
          ),
        );
      }

      return ExcelImportResult(
        importedCount: students.length,
        skippedCount: skipped,
      );
    } catch (e) {
      return ExcelImportResult(
        importedCount: 0,
        skippedCount: 0,
        errorMessage: 'حدث خطأ أثناء قراءة ملف الإكسل: $e',
      );
    }
  }

  static Future<List<Student>> extractStudentsFromBytes(
    List<int> bytes, {
    required double defaultFee,
  }) async {
    final excel = Excel.decodeBytes(bytes);
    if (excel.tables.isEmpty) return [];
    final sheet = excel.tables[excel.tables.keys.first];
    if (sheet == null || sheet.rows.length <= 1) return [];

    final List<Student> students = [];
    for (int i = 1; i < sheet.rows.length; i++) {
      final row = sheet.rows[i];
      final name = row.isNotEmpty ? _cellToString(row[0]) : '';
      if (name.isEmpty) continue;

      final rawGrade = row.length > 1 ? _cellToString(row[1]) : '';
      final grade = kSchoolGrades.contains(rawGrade)
          ? rawGrade
          : (rawGrade.isNotEmpty ? rawGrade : kSchoolGrades.first);

      final rawSection = row.length > 2 ? _cellToString(row[2]) : '';
      final section = rawSection.isNotEmpty ? rawSection : 'أ';

      final parsedAmount = row.length > 3 ? _cellToDouble(row[3]) : null;
      final requiredAmount = parsedAmount ?? defaultFee;

      final rawExempt = row.length > 4 ? _cellToString(row[4]) : '';
      final isExempt = _parseExempt(rawExempt);

      final rawReason = row.length > 5 ? _cellToString(row[5]) : '';
      final exemptReason = isExempt
          ? (rawReason.isNotEmpty ? rawReason : 'معفى')
          : (rawReason.isNotEmpty ? rawReason : null);

      students.add(
        Student(
          name: name,
          grade: grade,
          section: section,
          requiredAmount: isExempt ? 0 : requiredAmount,
          isExempt: isExempt,
          exemptReason: exemptReason,
        ),
      );
    }
    return students;
  }
}
