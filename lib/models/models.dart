class Student {
  final int? id;
  final String name;
  final String grade; // من الصف الأول إلى الثالث الثانوي
  final String section; // الشعبة (أ، ب، ج...)
  final double requiredAmount; // المبلغ المحدد الذي يجب دفعه
  final bool isExempt; // هل الطالب معفي؟
  final String? exemptReason; // سبب الإعفاء (يتيم، معسر، أبناء مدرسين...)
  typedef RowMap = Map<String, dynamic>;

  Student({
    this.id,
    required this.name,
    required this.grade,
    this.section = 'أ',
    required this.requiredAmount,
    this.isExempt = false,
    this.exemptReason,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'grade': grade,
        'section': section,
        'requiredAmount': requiredAmount,
        'isExempt': isExempt ? 1 : 0,
        'exemptReason': exemptReason,
      };

  factory Student.fromMap(Map<String, dynamic> map) => Student(
        id: map['id'],
        name: map['name'],
        grade: map['grade'],
        section: map['section'] ?? 'أ',
        requiredAmount: (map['requiredAmount'] as num).toDouble(),
        isExempt: map['isExempt'] == 1,
        exemptReason: map['exemptReason'],
      );
}

class Payment {
  final int? id;
  final int studentId;
  final String receiptNumber; // رقم إشعار الدفع
  final double amountPaid; // المبلغ المدفوع
  final String month; // الشهر (مثلاً: 2026-09)
  final String paymentDate; // تاريخ الدفع
  final String? notes;

  Payment({
    this.id,
    required this.studentId,
    required this.receiptNumber,
    required this.amountPaid,
    required this.month,
    required this.paymentDate,
    this.notes,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'studentId': studentId,
        'receiptNumber': receiptNumber,
        'amountPaid': amountPaid,
        'month': month,
        'paymentDate': paymentDate,
        'notes': notes,
      };

  factory Payment.fromMap(Map<String, dynamic> map) => Payment(
        id: map['id'],
        studentId: map['studentId'],
        receiptNumber: map['receiptNumber'],
        amountPaid: (map['amountPaid'] as num).toDouble(),
        month: map['month'],
        paymentDate: map['paymentDate'],
        notes: map['notes'],
      );
}

class AppSettings {
  final String currency;
  final double defaultFee;
  final String headerRight;
  final String headerCenter;
  final String headerLeft;
  final String footerRightSig;
  final String footerLeftSig;

  AppSettings({
    this.currency = 'ريال',
    this.defaultFee = 1000.0,
    this.headerRight = 'الجمهورية اليمنية\nوزارة التربية والتعليم\nمكتب التربية بالمديرية',
    this.headerCenter = 'كشف المساهمة المجتمعية\nللعام الدراسي 2026 - 2027م',
    this.headerLeft = 'التاريخ: ............\nالرقم: ............',
    this.footerRightSig = 'أمين الصندوق / المحصل\nالاسم: ..................\nالتوقيع: ................',
    this.footerLeftSig = 'مدير المدرسة\nالاسم: ..................\nالتوقيع: ................',
  });
}

const List<String> kSchoolGrades = [
  'الأول الابتدائي',
  'الثاني الابتدائي',
  'الثالث الابتدائي',
  'الرابع الابتدائي',
  'الخامس الابتدائي',
  'السادس الابتدائي',
  'الأول الإعدادي (السابع)',
  'الثاني الإعدادي (الثامن)',
  'الثالث الإعدادي (التاسع)',
  'الأول الثانوي',
  'الثاني الثانوي',
  'الثالث الثانوي',
];

