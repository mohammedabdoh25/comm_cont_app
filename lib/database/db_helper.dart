import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/models.dart';

class DBHelper {
  static final DBHelper instance = DBHelper._init();
  static Database? _database;

  DBHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('community_contribution.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);
    return await openDatabase(
      path,
      version: 2,
      onCreate: _createDB,
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createIndexes(db);
        }
      },
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE students (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        grade TEXT NOT NULL,
        section TEXT NOT NULL,
        requiredAmount REAL NOT NULL,
        isExempt INTEGER NOT NULL DEFAULT 0,
        exemptReason TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE payments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        studentId INTEGER NOT NULL,
        receiptNumber TEXT NOT NULL,
        amountPaid REAL NOT NULL,
        month TEXT NOT NULL,
        paymentDate TEXT NOT NULL,
        notes TEXT,
        FOREIGN KEY (studentId) REFERENCES students (id) ON DELETE CASCADE
      )
    ''');

    await _createIndexes(db);
  }

  Future<void> _createIndexes(Database db) async {
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_students_grade_name ON students(grade, name)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_payments_student_month ON payments(studentId, month)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_payments_month ON payments(month)',
    );
  }

  // --- عمليات الطلاب ---
  Future<int> insertStudent(Student student) async {
    final db = await instance.database;
    return await db.insert('students', student.toMap());
  }

  Future<int> insertStudentsBatch(List<Student> students) async {
    if (students.isEmpty) return 0;
    final db = await instance.database;
    final batch = db.batch();
    for (final student in students) {
      batch.insert('students', student.toMap());
    }
    final results = await batch.commit(noResult: false);
    return results.length;
  }

  Future<int> updateStudent(Student student) async {
    final db = await instance.database;
    return await db.update(
      'students',
      student.toMap(),
      where: 'id = ?',
      whereArgs: [student.id],
    );
  }

  Future<int> deleteStudent(int id) async {
    final db = await instance.database;
    return await db.delete('students', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<Student>> getStudents({String? grade, String? query}) async {
    final db = await instance.database;
    String whereClause = '1=1';
    List<dynamic> args = [];

    if (grade != null && grade != 'الكل') {
      whereClause += ' AND grade = ?';
      args.add(grade);
    }
    if (query != null && query.isNotEmpty) {
      whereClause += ' AND name LIKE ?';
      args.add('%$query%');
    }

    final result = await db.query(
      'students',
      where: whereClause,
      whereArgs: args,
      orderBy: 'grade, name ASC',
    );
    return result.map((e) => Student.fromMap(e)).toList();
  }

  // --- عمليات المدفوعات ---
  Future<int> insertPayment(Payment payment) async {
    final db = await instance.database;
    return await db.insert('payments', payment.toMap());
  }

  Future<List<RowMap>> getPaymentsForStudentInMonth(
    int studentId,
    String month,
  ) async {
    final db = await instance.database;
    return await db.query(
      'payments',
      where: 'studentId = ? AND month = ?',
      whereArgs: [studentId, month.trim()],
      orderBy: 'id DESC',
    );
  }

  Future<List<RowMap>> getPaymentsWithStudents({String? month}) async {
    final db = await instance.database;
    String sql = '''
      SELECT p.*, s.name as studentName, s.grade as studentGrade, s.section as studentSection
      FROM payments p
      INNER JOIN students s ON p.studentId = s.id
    ''';
    List<dynamic> args = [];
    if (month != null && month.isNotEmpty) {
      sql += ' WHERE p.month = ?';
      args.add(month);
    }
    sql += ' ORDER BY p.id DESC';
    return await db.rawQuery(sql, args);
  }

  // --- الاستعلامات المحاسبية والتلخيصية ---
  Future<List<RowMap>> getFinancialSummary({
    String? grade,
    String? month,
  }) async {
    final db = await instance.database;
    final List<String> joinConditions = ['s.id = p.studentId'];
    final List<dynamic> args = [];

    if (month != null && month != 'الكل' && month.trim().isNotEmpty) {
      joinConditions.add('p.month = ?');
      args.add(month.trim());
    }

    String whereClause = '';
    if (grade != null && grade != 'الكل' && grade.trim().isNotEmpty) {
      whereClause = 'WHERE s.grade = ?';
      args.add(grade.trim());
    }

    final sql = '''
      SELECT 
        s.id,
        s.name,
        s.grade,
        s.section,
        s.requiredAmount,
        s.isExempt,
        s.exemptReason,
        COALESCE(SUM(p.amountPaid), 0) as totalPaid
      FROM students s
      LEFT JOIN payments p ON ${joinConditions.join(' AND ')}
      $whereClause
      GROUP BY s.id
      ORDER BY s.grade, s.name ASC
    ''';
    return await db.rawQuery(sql, args);
  }
}
