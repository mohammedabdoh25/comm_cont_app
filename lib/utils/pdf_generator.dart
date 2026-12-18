import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';

class PdfGenerator {
  static pw.Font? _cachedArabicFont;

  static Future<AppSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final def = AppSettings();
    return AppSettings(
      currency: prefs.getString('currency') ?? def.currency,
      defaultFee: prefs.getDouble('defaultFee') ?? def.defaultFee,
      headerRight: prefs.getString('headerRight') ?? def.headerRight,
      headerCenter: prefs.getString('headerCenter') ?? def.headerCenter,
      headerLeft: prefs.getString('headerLeft') ?? def.headerLeft,
      footerRightSig: prefs.getString('footerRightSig') ?? def.footerRightSig,
      footerLeftSig: prefs.getString('footerLeftSig') ?? def.footerLeftSig,
    );
  }

  static Future<pw.Font> _loadArabicFont() async {
    if (_cachedArabicFont != null) return _cachedArabicFont!;
    final fontData = await rootBundle.load('assets/fonts/Amiri-Regular.ttf');
    _cachedArabicFont = pw.Font.ttf(fontData);
    return _cachedArabicFont!;
  }

  // ترويسة ثلاثية مطابقة للإكسل (يمين - وسط - يسار)
  static pw.Widget _buildHeader(AppSettings settings) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 10),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
            bottom: pw.BorderSide(width: 1.5, color: PdfColors.grey700)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            child: pw.Text(settings.headerRight,
                textAlign: pw.TextAlign.right,
                style: const pw.TextStyle(fontSize: 10)),
          ),
          pw.Expanded(
            child: pw.Text(settings.headerCenter,
                textAlign: pw.TextAlign.center,
                style:
                    pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          ),
          pw.Expanded(
            child: pw.Text(settings.headerLeft,
                textAlign: pw.TextAlign.left,
                style: const pw.TextStyle(fontSize: 10)),
          ),
        ],
      ),
    );
  }

  // تذييل التواقيع (يمين ويسار)
  static pw.Widget _buildFooter(AppSettings settings) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 25),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(settings.footerRightSig,
              textAlign: pw.TextAlign.center,
              style: const pw.TextStyle(fontSize: 10)),
          pw.Text(settings.footerLeftSig,
              textAlign: pw.TextAlign.center,
              style: const pw.TextStyle(fontSize: 10)),
        ],
      ),
    );
  }

  // 1. إصدار إشعار دفع (إيصال قبض) لطالب
  static Future<void> printPaymentReceipt({
    required Student student,
    required Payment payment,
  }) async {
    final font = await _loadArabicFont();
    final settings = await loadSettings();
    final pdf = pw.Document();

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a5.landscape,
        textDirection: pw.TextDirection.rtl,
        theme: pw.ThemeData.withFont(base: font, bold: font),
        build: (context) {
          return pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.teal800, width: 2),
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                _buildHeader(settings),
                pw.SizedBox(height: 10),
                pw.Center(
                  child: pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                        horizontal: 16, vertical: 4),
                    color: PdfColors.teal50,
                    child: pw.Text(
                        'إشعار استلام مساهمة مجتمعية رقم (${payment.receiptNumber})',
                        style: const pw.TextStyle(
                            fontSize: 13, color: PdfColors.teal900)),
                  ),
                ),
                pw.SizedBox(height: 12),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('استلمنا من الطالب/ة: ${student.name}',
                        style: const pw.TextStyle(fontSize: 12)),
                    pw.Text('التاريخ: ${payment.paymentDate}',
                        style: const pw.TextStyle(fontSize: 11)),
                  ],
                ),
                pw.SizedBox(height: 6),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                        'الصف الدراسي: ${student.grade} (${student.section})',
                        style: const pw.TextStyle(fontSize: 11)),
                    pw.Text('عن شهر: ${payment.month}',
                        style: const pw.TextStyle(fontSize: 11)),
                  ],
                ),
                pw.SizedBox(height: 8),
                pw.Container(
                  padding: const pw.EdgeInsets.all(8),
                  color: PdfColors.grey100,
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                          'المبلغ المدفوع: ${payment.amountPaid.toStringAsFixed(0)} ${settings.currency}',
                          style: const pw.TextStyle(
                              fontSize: 13, color: PdfColors.green900)),
                      pw.Text(
                          'المقرر الشهري: ${student.requiredAmount.toStringAsFixed(0)} ${settings.currency}',
                          style: const pw.TextStyle(fontSize: 11)),
                    ],
                  ),
                ),
                if (payment.notes != null && payment.notes!.isNotEmpty)
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(top: 6),
                    child: pw.Text('ملاحظات: ${payment.notes}',
                        style: const pw.TextStyle(fontSize: 10)),
                  ),
                pw.Spacer(),
                _buildFooter(settings),
              ],
            ),
          );
        },
      ),
    );

    await Printing.layoutPdf(onLayout: (format) async => pdf.save());
  }

  // 2. إصدار التقارير التلخيصية والمحاسبية الشاملة
  static Future<void> printSummaryReport({
    required String reportTitle,
    required List<dynamic> rows,
  }) async {
    final font = await _loadArabicFont();
    final settings = await loadSettings();
    final pdf = pw.Document();

    double totalRequired = 0;
    double totalCollected = 0;
    double totalRemaining = 0;
    int paidCount = 0;
    int unpaidCount = 0;
    int exemptCount = 0;

    for (var r in rows) {
      bool isExempt = r['isExempt'] == 1;
      double req = isExempt ? 0 : (r['requiredAmount'] as num).toDouble();
      double paid = (r['totalPaid'] as num).toDouble();
      double rem = isExempt ? 0 : (req - paid).clamp(0, double.infinity);

      totalRequired += req;
      totalCollected += paid;
      totalRemaining += rem;

      if (isExempt) {
        exemptCount++;
      } else if (paid >= req && req > 0) {
        paidCount++;
      } else {
        unpaidCount++;
      }
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        theme: pw.ThemeData.withFont(base: font, bold: font),
        header: (context) => _buildHeader(settings),
        footer: (context) => _buildFooter(settings),
        build: (context) => [
          pw.SizedBox(height: 10),
          pw.Center(
            child: pw.Text(reportTitle,
                style:
                    const pw.TextStyle(fontSize: 14, color: PdfColors.teal900)),
          ),
          pw.SizedBox(height: 10),
          // جدول البيانات الرئيسي
          pw.TableHelper.fromTextArray(
            context: context,
            headerStyle:
                const pw.TextStyle(color: PdfColors.white, fontSize: 10),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.teal800),
            cellStyle: const pw.TextStyle(fontSize: 9),
            cellAlignment: pw.Alignment.center,
            headers: [
              'الحالة',
              'المتبقي',
              'المدفوع',
              'المقرر',
              'الصف',
              'اسم الطالب',
              'م'
            ],
            data: List.generate(rows.length, (index) {
              final r = rows[index];
              final bool isExempt = r['isExempt'] == 1;
              final double req =
                  isExempt ? 0 : (r['requiredAmount'] as num).toDouble();
              final double paid = (r['totalPaid'] as num).toDouble();
              final double rem =
                  isExempt ? 0 : (req - paid).clamp(0, double.infinity);

              String status = isExempt
                  ? 'معفي (${r['exemptReason'] ?? ''})'
                  : (paid >= req
                      ? 'مسدد بالكامل'
                      : (paid > 0 ? 'مسدد جزئياً' : 'لم يدفع'));

              return [
                status,
                rem.toStringAsFixed(0),
                paid.toStringAsFixed(0),
                req.toStringAsFixed(0),
                '${r['grade']} (${r['section']})',
                r['name'],
                '${index + 1}',
              ];
            }),
          ),
          pw.SizedBox(height: 15),
          // الخلاصة المحاسبية والإحصائية
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              border: pw.Border.all(color: PdfColors.grey400),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('الخلاصة المحاسبية والإحصائية:',
                    style: const pw.TextStyle(
                        fontSize: 11, color: PdfColors.teal900)),
                pw.SizedBox(height: 5),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                        'إجمالي المطلوب تحصيله: ${totalRequired.toStringAsFixed(0)} ${settings.currency}'),
                    pw.Text(
                        'إجمالي المحصل الفعلي: ${totalCollected.toStringAsFixed(0)} ${settings.currency}'),
                    pw.Text(
                        'إجمالي المتبقي: ${totalRemaining.toStringAsFixed(0)} ${settings.currency}'),
                  ],
                ),
                pw.SizedBox(height: 5),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('عدد المسددين: $paidCount'),
                    pw.Text('غير المسددين/الجزئي: $unpaidCount'),
                    pw.Text('المعفيين: $exemptCount'),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );

    await Printing.layoutPdf(onLayout: (format) async => pdf.save());
  }
}
