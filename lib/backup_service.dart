import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sqflite/sqflite.dart';
import 'database.dart';

class BackupService {
  static Future<File> createBackup() async {
    final db = SavingsDb.instance.db;
    await db.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)');
    final sourcePath = await SavingsDb.instance.databaseFilePath();
    final source = File(sourcePath);
    if (!await source.exists()) throw StateError('Database tidak ditemukan.');
    final dir = await getApplicationDocumentsDirectory();
    final backupDir = Directory(p.join(dir.path, 'Backup_Tabungan'));
    if (!await backupDir.exists()) await backupDir.create(recursive: true);
    final stamp = DateTime.now().toIso8601String().replaceAll(':', '-').replaceAll('.', '-');
    final target = File(p.join(backupDir.path, 'Backup_Tabungan_$stamp.sqlite3'));
    await source.copy(target.path);
    return target;
  }

  static Future<void> shareBackup(File file) async {
    await Share.shareXFiles([XFile(file.path)], text: 'Backup data Tabungan Siswa. Simpan file ini di tempat aman.');
  }

  static Future<File?> chooseBackup() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['sqlite3','db'], withData: false);
    if (result == null || result.files.single.path == null) return null;
    return File(result.files.single.path!);
  }

  static Future<void> restoreFrom(File selected) async {
    if (!await selected.exists()) throw StateError('File backup tidak ditemukan.');
    final bytes = await selected.openRead(0, 16).fold<List<int>>([], (a,b)=>a..addAll(b));
    const sqliteHeader = [83,81,76,105,116,101,32,102,111,114,109,97,116,32,51,0];
    if (bytes.length != sqliteHeader.length || !List.generate(bytes.length, (i)=>bytes[i]==sqliteHeader[i]).every((v)=>v)) {
      throw FormatException('File bukan database SQLite yang valid.');
    }
    final tempDir = await getTemporaryDirectory();
    final validationPath = p.join(tempDir.path, 'restore_validation.sqlite3');
    final validationFile = File(validationPath);
    if (await validationFile.exists()) await validationFile.delete();
    await selected.copy(validationPath);
    Database? validationDb;
    try {
      validationDb = await openDatabase(validationPath, readOnly: true);
      final integrity = await validationDb.rawQuery('PRAGMA integrity_check');
      if (integrity.isEmpty || integrity.first.values.first != 'ok') throw StateError('Database backup tidak lolos pemeriksaan integritas.');
      final tables = await validationDb.rawQuery("SELECT name FROM sqlite_master WHERE type='table'");
      final names = tables.map((r)=>r['name'] as String).toSet();
      if (!names.containsAll(['students','transactions_ledger','audit_logs'])) throw StateError('Backup bukan data aplikasi Tabungan Siswa.');
    } finally {
      await validationDb?.close();
      if (await validationFile.exists()) await validationFile.delete();
    }

    final targetPath = await SavingsDb.instance.databaseFilePath();
    final target = File(targetPath);
    final safetyPath = p.join(tempDir.path, 'before_restore_safety.sqlite3');
    if (await target.exists()) {
      await SavingsDb.instance.db.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)');
      await target.copy(safetyPath);
    }
    await SavingsDb.instance.closeForRestore();
    for (final sidecar in [File('$targetPath-wal'), File('$targetPath-shm')]) { if(await sidecar.exists()) await sidecar.delete(); }
    try {
      await selected.copy(targetPath);
      await SavingsDb.instance.init();
      final check = await SavingsDb.instance.db.rawQuery('PRAGMA integrity_check');
      if (check.isEmpty || check.first.values.first != 'ok') throw StateError('Restore gagal pemeriksaan integritas setelah pemasangan.');
    } catch (_) {
      await SavingsDb.instance.closeForRestore();
      if (await File(safetyPath).exists()) await File(safetyPath).copy(targetPath);
      await SavingsDb.instance.init();
      rethrow;
    } finally {
      if (await File(safetyPath).exists()) await File(safetyPath).delete();
    }
  }
}
