import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'ledger_rules.dart';

enum TransactionType { deposit, withdrawal }

class Student {
  final int id;
  final String name;
  final String className;
  final bool active;
  const Student({required this.id, required this.name, required this.className, required this.active});
  factory Student.fromMap(Map<String, Object?> map) => Student(
    id: map['id'] as int,
    name: map['name'] as String,
    className: map['class_name'] as String,
    active: (map['is_active'] as int) == 1,
  );
}

class SavingsTransaction {
  final int id;
  final int studentId;
  final String studentNameSnapshot;
  final String classSnapshot;
  final TransactionType type;
  final int amount;
  final DateTime dateTime;
  final bool voided;
  const SavingsTransaction({required this.id, required this.studentId, required this.studentNameSnapshot,
    required this.classSnapshot, required this.type, required this.amount, required this.dateTime, this.voided=false});
  factory SavingsTransaction.fromMap(Map<String, Object?> map) => SavingsTransaction(
    id: map['id'] as int,
    studentId: map['student_id'] as int,
    studentNameSnapshot: map['student_name_snapshot'] as String,
    classSnapshot: map['class_snapshot'] as String,
    type: map['type'] == 'deposit' ? TransactionType.deposit : TransactionType.withdrawal,
    amount: map['amount'] as int,
    dateTime: DateTime.parse(map['transaction_datetime'] as String),
    voided: (map['is_void'] as int? ?? 0) == 1,
  );
}

class AuditEntry {
  final int id;
  final String action;
  final String details;
  final DateTime at;
  const AuditEntry({required this.id, required this.action, required this.details, required this.at});
  factory AuditEntry.fromMap(Map<String,Object?> m) => AuditEntry(
    id:m['id'] as int, action:m['action'] as String, details:m['details'] as String,
    at:DateTime.parse(m['created_at'] as String));
}

class SavingsDb {
  SavingsDb._();
  static final SavingsDb instance = SavingsDb._();
  Database? _db;
  Database get db => _db!;

  Future<void> init() async {
    if (_db != null) return;
    final directory = await getDatabasesPath();
    final file = p.join(directory, 'student_savings.sqlite3');
    _db = await openDatabase(file, version: 3, onConfigure: (db) async {
      await db.execute('PRAGMA foreign_keys = ON');
      await db.execute('PRAGMA journal_mode = WAL');
      await db.execute('PRAGMA synchronous = FULL');
    }, onCreate: (db, version) async {
      await _createSchema(db);
    }, onUpgrade: (db, oldVersion, newVersion) async {
      if (oldVersion < 2) {
        await db.execute("ALTER TABLE transactions_ledger ADD COLUMN is_void INTEGER NOT NULL DEFAULT 0 CHECK(is_void IN (0,1))");
        await db.execute("CREATE TABLE audit_logs (id INTEGER PRIMARY KEY AUTOINCREMENT, action TEXT NOT NULL, details TEXT NOT NULL, created_at TEXT NOT NULL)");
      }
      if (oldVersion < 3) {
        await db.execute("CREATE TABLE reconciliations (id INTEGER PRIMARY KEY AUTOINCREMENT, app_balance INTEGER NOT NULL, cash_counted INTEGER NOT NULL, difference INTEGER NOT NULL, notes TEXT NOT NULL, created_at TEXT NOT NULL)");
      }
    });
  }

  Future<void> _createSchema(Database db) async {
    await db.execute('CREATE TABLE students (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, class_name TEXT NOT NULL, is_active INTEGER NOT NULL DEFAULT 1 CHECK(is_active IN (0,1)), created_at TEXT NOT NULL, updated_at TEXT NOT NULL)');
    await db.execute('CREATE TABLE transactions_ledger (id INTEGER PRIMARY KEY AUTOINCREMENT, student_id INTEGER NOT NULL, student_name_snapshot TEXT NOT NULL, class_snapshot TEXT NOT NULL, type TEXT NOT NULL CHECK(type IN (\'deposit\',\'withdrawal\')), amount INTEGER NOT NULL CHECK(amount > 0), transaction_datetime TEXT NOT NULL, created_at TEXT NOT NULL, is_void INTEGER NOT NULL DEFAULT 0 CHECK(is_void IN (0,1)), FOREIGN KEY(student_id) REFERENCES students(id))');
    await db.execute('CREATE INDEX idx_transactions_student ON transactions_ledger(student_id)');
    await db.execute('CREATE INDEX idx_transactions_time ON transactions_ledger(transaction_datetime)');
    await db.execute('CREATE TABLE audit_logs (id INTEGER PRIMARY KEY AUTOINCREMENT, action TEXT NOT NULL, details TEXT NOT NULL, created_at TEXT NOT NULL)');
    await db.execute('CREATE TABLE reconciliations (id INTEGER PRIMARY KEY AUTOINCREMENT, app_balance INTEGER NOT NULL, cash_counted INTEGER NOT NULL, difference INTEGER NOT NULL, notes TEXT NOT NULL, created_at TEXT NOT NULL)');
  }

  Future<void> _audit(Transaction txn, String action, String details) async {
    await txn.insert('audit_logs', {'action':action,'details':details,'created_at':DateTime.now().toIso8601String()});
  }

  Future<List<Student>> getStudents({bool includeInactive=false}) async {
    final rows = await db.query('students', where: includeInactive ? null : 'is_active = 1', orderBy: 'name COLLATE NOCASE');
    return rows.map(Student.fromMap).toList();
  }

  Future<void> addStudent(String name, String className) async {
    if (name.trim().isEmpty || className.trim().isEmpty) throw ArgumentError('Nama dan kelas wajib diisi');
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      final id = await txn.insert('students', {'name': name.trim(), 'class_name': className.trim(), 'is_active': 1, 'created_at': now, 'updated_at': now});
      await _audit(txn, 'STUDENT_ADD', 'Siswa #$id ditambahkan: $name ($className)');
    });
  }

  Future<void> editStudent(Student student, String newName, String newClass) async {
    if (newName.trim().isEmpty || newClass.trim().isEmpty) throw ArgumentError('Nama dan kelas wajib diisi');
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      await txn.update('students', {'name':newName.trim(),'class_name':newClass.trim(),'updated_at':now}, where:'id=?',[student.id]);
      await _audit(txn,'STUDENT_EDIT','Siswa #${student.id}: ${student.name} (${student.className}) => $newName ($newClass)');
    });
  }

  Future<void> deactivateStudent(Student student) async {
    await db.transaction((txn) async {
      await txn.update('students', {'is_active':0,'updated_at':DateTime.now().toIso8601String()}, where:'id=?',[student.id]);
      await _audit(txn,'STUDENT_ARCHIVE','Siswa #${student.id} dinonaktifkan: ${student.name}');
    });
  }

  Future<List<SavingsTransaction>> getTransactions({int? studentId, bool includeVoided=false}) async {
    String? whereClause;
    List<Object?>? args;
    if(studentId != null && !includeVoided) { whereClause='student_id=? AND is_void=0'; args=[studentId]; }
    else if(studentId != null) { whereClause='student_id=?'; args=[studentId]; }
    else if(!includeVoided) { whereClause='is_void=0'; }
    final rows = await db.query('transactions_ledger', where:whereClause, whereArgs:args, orderBy:'transaction_datetime DESC, id DESC');
    return rows.map(SavingsTransaction.fromMap).toList();
  }

  Future<List<AuditEntry>> getAudit() async {
    final rows = await db.query('audit_logs', orderBy:'id DESC');
    return rows.map(AuditEntry.fromMap).toList();
  }

  Future<int> getStudentBalance(int studentId) async {
    final result = await db.rawQuery("SELECT COALESCE(SUM(CASE WHEN type='deposit' THEN amount ELSE -amount END), 0) AS balance FROM transactions_ledger WHERE student_id = ? AND is_void=0", [studentId]);
    return (result.first['balance'] as int?) ?? 0;
  }

  Future<Map<String,int>> totals() async {
    final rows = await db.rawQuery("SELECT COALESCE(SUM(CASE WHEN type='deposit' THEN amount ELSE 0 END),0) AS deposits, COALESCE(SUM(CASE WHEN type='withdrawal' THEN amount ELSE 0 END),0) AS withdrawals FROM transactions_ledger WHERE is_void=0");
    return {'deposits': rows.first['deposits'] as int, 'withdrawals': rows.first['withdrawals'] as int};
  }

  Future<void> addTransaction(Student student, TransactionType type, int amount, DateTime timestamp) async {
    if (amount <= 0) throw ArgumentError('Nominal harus lebih besar dari nol');
    await db.transaction((txn) async {
      if (type == TransactionType.withdrawal) {
        final row = await txn.rawQuery("SELECT COALESCE(SUM(CASE WHEN type='deposit' THEN amount ELSE -amount END),0) AS balance FROM transactions_ledger WHERE student_id=? AND is_void=0", [student.id]);
        final current = (row.first['balance'] as int?) ?? 0;
        if (!LedgerRules.canWithdraw(current, amount)) throw StateError('Saldo tidak mencukupi');
      }
      final transactionId = await txn.insert('transactions_ledger', {'student_id':student.id,'student_name_snapshot':student.name,'class_snapshot':student.className,'type':type==TransactionType.deposit?'deposit':'withdrawal','amount':amount,'transaction_datetime':timestamp.toIso8601String(),'created_at':DateTime.now().toIso8601String(),'is_void':0});
      await _audit(txn,'TRANSACTION_ADD','Transaksi #$transactionId: ${student.name} ${type.name} Rp$amount');
    });
  }

  /// Mark an incorrect entry as void; never erase its record. Re-enter the corrected transaction separately.
  Future<void> voidTransaction(SavingsTransaction item, String reason) async {
    if (reason.trim().length < 3) throw ArgumentError('Alasan koreksi wajib diisi');
    await db.transaction((txn) async {
      final rows = await txn.query('transactions_ledger', where:'id=? AND is_void=0', whereArgs:[item.id]);
      if (rows.isEmpty) throw StateError('Transaksi tidak aktif atau tidak ditemukan');
      await txn.update('transactions_ledger', {'is_void':1}, where:'id=?', whereArgs:[item.id]);
      await _audit(txn,'TRANSACTION_VOID','Transaksi #${item.id} dibatalkan. Alasan: $reason. Nilai asli: ${item.studentNameSnapshot}, ${item.type.name}, Rp${item.amount}');
    });
  }
  Future<int> appBalance() async {
    final t = await totals();
    return LedgerRules.balance(t['deposits']!, t['withdrawals']!);
  }

  Future<void> saveReconciliation(int cashCounted, String notes) async {
    if (cashCounted < 0) throw ArgumentError('Jumlah uang tunai tidak boleh negatif');
    final balance = await appBalance();
    final difference = cashCounted - balance;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      await txn.insert('reconciliations', {'app_balance':balance,'cash_counted':cashCounted,'difference':difference,'notes':notes.trim(),'created_at':now});
      await _audit(txn,'RECONCILIATION','Pencocokan saldo: saldo aplikasi Rp$balance, uang fisik Rp$cashCounted, selisih Rp$difference. Catatan: ${notes.trim()}');
    });
  }

  Future<List<Map<String,Object?>>> getReconciliations() async => db.query('reconciliations', orderBy:'id DESC');

  Future<String> databaseFilePath() async {
    final directory = await getDatabasesPath();
    return p.join(directory, 'student_savings.sqlite3');
  }

  Future<void> closeForRestore() async {
    await _db?.close();
    _db = null;
  }

}
