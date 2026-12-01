import 'dart:io';
import 'dart:convert';
import 'package:archive/archive.dart';
import 'package:excel/excel.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:cross_file/cross_file.dart';
import 'database.dart';
import 'ledger_rules.dart';

class ExportService {
  static Future<Directory> _folder() async {
    final root = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(root.path, 'Laporan_Tabungan'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }
  static List<SavingsTransaction> _filter(List<SavingsTransaction> items, DateTime start, DateTime end) {
    return items.where((t) => !t.voided && LedgerRules.isWithinDateRange(t.dateTime, start, end)).toList()
      ..sort((a,b)=>a.dateTime.compareTo(b.dateTime));
  }
  static String _rp(int value) => 'Rp ${value.toString()}';
  static Future<File> createExcel(DateTime start, DateTime end) async {
    final all = await SavingsDb.instance.getTransactions(includeVoided: true);
    final tx = _filter(all,start,end);
    final students = await SavingsDb.instance.getStudents(includeInactive:true);
    final excel = Excel.createExcel();
    final ledger = excel['Transaksi'];
    ledger.appendRow(['No','Tanggal dan jam','Nama','Kelas','Menabung (Rp)','Diambil (Rp)','Status'].map((v)=>TextCellValue(v)).toList());
    for(var i=0;i<tx.length;i++) {
      final t=tx[i];
      ledger.appendRow([IntCellValue(i+1),TextCellValue(t.dateTime.toLocal().toString()),TextCellValue(t.studentNameSnapshot),TextCellValue(t.classSnapshot),IntCellValue(t.type==TransactionType.deposit?t.amount:0),IntCellValue(t.type==TransactionType.withdrawal?t.amount:0),TextCellValue('Aktif')]);
    }
    final summary=excel['Saldo Siswa'];
    summary.appendRow(['No','Nama','Kelas','Total Menabung (Rp)','Total Diambil (Rp)','Saldo (Rp)','Status'].map((v)=>TextCellValue(v)).toList());
    for(var i=0;i<students.length;i++) {
      final s=students[i]; final entries=all.where((t)=>t.studentId==s.id&&!t.voided).toList();
      final deposits=entries.where((t)=>t.type==TransactionType.deposit).fold<int>(0,(a,t)=>a+t.amount);
      final withdrawals=entries.where((t)=>t.type==TransactionType.withdrawal).fold<int>(0,(a,t)=>a+t.amount);
      summary.appendRow([IntCellValue(i+1),TextCellValue(s.name),TextCellValue(s.className),IntCellValue(deposits),IntCellValue(withdrawals),IntCellValue(deposits-withdrawals),TextCellValue(s.active?'Aktif':'Nonaktif')]);
    }
    excel.delete('Sheet1');
    final bytes=excel.encode(); if(bytes==null) throw Exception('Gagal membuat file Excel');
    final dir=await _folder(); final file=File(p.join(dir.path,'Laporan_Tabungan_${start.year}${start.month.toString().padLeft(2,'0')}${start.day.toString().padLeft(2,'0')}_${end.year}${end.month.toString().padLeft(2,'0')}${end.day.toString().padLeft(2,'0')}.xlsx'));
    await file.writeAsBytes(bytes,flush:true); return file;
  }
  static String _xml(String text) => const HtmlEscape().convert(text).replaceAll('&amp;','&amp;');
  static String _para(String text,{bool bold=false}) => '<w:p><w:r>${bold?'<w:rPr><w:b/></w:rPr>':''}<w:t xml:space="preserve">${_xml(text)}</w:t></w:r></w:p>';
  static Future<File> createWord(DateTime start, DateTime end) async {
    final all=await SavingsDb.instance.getTransactions(includeVoided:true); final tx=_filter(all,start,end);
    final students=await SavingsDb.instance.getStudents(includeInactive:true);
    final totalDeposit=tx.where((t)=>t.type==TransactionType.deposit).fold<int>(0,(a,t)=>a+t.amount);
    final totalWithdraw=tx.where((t)=>t.type==TransactionType.withdrawal).fold<int>(0,(a,t)=>a+t.amount);
    final paragraphs=StringBuffer();
    paragraphs.write(_para('LAPORAN TABUNGAN SISWA',bold:true));
    paragraphs.write(_para('Periode: ${start.day}/${start.month}/${start.year} sampai ${end.day}/${end.month}/${end.year}'));
    paragraphs.write(_para('Jumlah transaksi: ${tx.length}'));
    paragraphs.write(_para('Total menabung: ${_rp(totalDeposit)}'));
    paragraphs.write(_para('Total diambil: ${_rp(totalWithdraw)}'));
    paragraphs.write(_para('Saldo bersih periode: ${_rp(totalDeposit-totalWithdraw)}'));
    paragraphs.write(_para('DAFTAR TRANSAKSI',bold:true));
    paragraphs.write(_para('No | Tanggal & Jam | Nama | Kelas | Menabung | Diambil'));
    for(var i=0;i<tx.length;i++){final t=tx[i];paragraphs.write(_para('${i+1} | ${t.dateTime.toLocal()} | ${t.studentNameSnapshot} | ${t.classSnapshot} | ${t.type==TransactionType.deposit?_rp(t.amount):'-'} | ${t.type==TransactionType.withdrawal?_rp(t.amount):'-'}'));}
    paragraphs.write(_para('SALDO SISWA (SELURUH RIWAYAT)',bold:true));
    for(final s in students){final rows=all.where((t)=>t.studentId==s.id&&!t.voided);final d=rows.where((t)=>t.type==TransactionType.deposit).fold<int>(0,(a,t)=>a+t.amount);final w=rows.where((t)=>t.type==TransactionType.withdrawal).fold<int>(0,(a,t)=>a+t.amount);paragraphs.write(_para('${s.name} | ${s.className} | Menabung ${_rp(d)} | Diambil ${_rp(w)} | Saldo ${_rp(d-w)}${s.active?'':' | Nonaktif'}'));}
    final documentXml='<?xml version="1.0" encoding="UTF-8" standalone="yes"?><w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>${paragraphs.toString()}<w:sectPr><w:pgSz w:w="11906" w:h="16838"/><w:pgMar w:top="1440" w:right="1440" w:bottom="1440" w:left="1440"/></w:sectPr></w:body></w:document>';
    final archive=Archive();
    void add(String name,String content){final b=utf8.encode(content);archive.addFile(ArchiveFile(name,b.length,b));}
    add('[Content_Types].xml','<?xml version="1.0" encoding="UTF-8"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>');
    add('_rels/.rels','<?xml version="1.0" encoding="UTF-8"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>');
    add('word/document.xml',documentXml);
    final zip=ZipEncoder().encode(archive); if(zip==null)throw Exception('Gagal membuat dokumen Word');
    final dir=await _folder();final file=File(p.join(dir.path,'Laporan_Tabungan_${start.year}${start.month.toString().padLeft(2,'0')}${start.day.toString().padLeft(2,'0')}_${end.year}${end.month.toString().padLeft(2,'0')}${end.day.toString().padLeft(2,'0')}.docx'));
    await file.writeAsBytes(zip,flush:true);return file;
  }
  static Future<void> shareFile(File file) async => Share.shareXFiles([XFile(file.path)],text:'Laporan tabungan siswa');
}
