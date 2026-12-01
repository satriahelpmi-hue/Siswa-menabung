import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'database.dart';
import 'export_service.dart';
import 'backup_service.dart';
import 'ledger_rules.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SavingsDb.instance.init();
  runApp(const SavingsApp());
}

class SavingsApp extends StatelessWidget {
  const SavingsApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Tabungan Siswa',
    theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF55745E)),
      scaffoldBackgroundColor: const Color(0xFFF6F7F3), useMaterial3: true,
      inputDecorationTheme: const InputDecorationTheme(filled: true, fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14)))),
      cardTheme: const CardTheme(color: Colors.white, elevation: 0)),
    home: const HomePage(),
  );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<Student> students = [];
  List<SavingsTransaction> transactions = [];
  Map<String,int> total = {'deposits':0,'withdrawals':0};
  bool busy = false;
  final money = NumberFormat.currency(locale:'id_ID', symbol:'Rp ', decimalDigits:0);
  String rupiah(int n) => money.format(n);

  @override void initState(){ super.initState(); refresh(); }
  Future<void> refresh() async {
    final s = await SavingsDb.instance.getStudents();
    final t = await SavingsDb.instance.getTransactions();
    final sum = await SavingsDb.instance.totals();
    if(!mounted) return;
    setState(() { students=s; transactions=t; total=sum; });
  }
  int get balance => (total['deposits']??0)-(total['withdrawals']??0);
  void message(String m){ if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(m))); }

  Future<void> studentDialog({Student? student}) async {
    final name=TextEditingController(text:student?.name??'');
    final cls=TextEditingController(text:student?.className??'');
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(student==null?'Tambah siswa':'Edit siswa'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[TextField(controller:name, autofocus:true, textCapitalization:TextCapitalization.words, decoration:const InputDecoration(labelText:'Nama lengkap')), const SizedBox(height:10), TextField(controller:cls, decoration:const InputDecoration(labelText:'Kelas'))]),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Batal')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Simpan'))]));
    if(ok!=true)return;
    if(name.text.trim().isEmpty||cls.text.trim().isEmpty){message('Nama dan kelas wajib diisi.');return;}
    try { if(student==null) await SavingsDb.instance.addStudent(name.text.trim(),cls.text.trim()); else await SavingsDb.instance.editStudent(student,name.text.trim(),cls.text.trim()); await refresh(); }
    catch(_){message('Gagal menyimpan data siswa.');}
  }

  Future<void> studentsPage() async {
    final all=await SavingsDb.instance.getStudents(includeInactive:true);
    if(!mounted)return;
    await Navigator.push(context,MaterialPageRoute(builder:(_)=>StudentListPage(
      initial:all, money:money, onChanged:refresh, onEdit:studentDialog, onArchive:(s) async {
        final confirm=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Nonaktifkan siswa?'),content:Text('${s.name} akan disembunyikan dari pilihan transaksi. Riwayat dan saldo tetap disimpan.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Batal')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Nonaktifkan'))]));
        if(confirm==true){await SavingsDb.instance.deactivateStudent(s);await refresh();}
      }))));
    await refresh();
  }

  Future<void> addTransaction() async {
    if(students.isEmpty){message('Tambahkan data siswa terlebih dahulu.');return;}
    Student? selected; TransactionType type=TransactionType.deposit;
    final amountCtrl=TextEditingController();
    final confirmed=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(
      title:const Text('Catat transaksi'), content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        DropdownButtonFormField<Student>(value:selected,isExpanded:true,decoration:const InputDecoration(labelText:'Siswa'),items:students.map((s)=>DropdownMenuItem(value:s,child:Text('${s.name} • ${s.className}',overflow:TextOverflow.ellipsis))).toList(),onChanged:(s)=>setDialog(()=>selected=s),),
        const SizedBox(height:12), SegmentedButton<TransactionType>(segments:const [ButtonSegment(value:TransactionType.deposit,label:Text('Menabung'),icon:Icon(Icons.add)),ButtonSegment(value:TransactionType.withdrawal,label:Text('Diambil'),icon:Icon(Icons.remove))],selected:{type},onSelectionChanged:(v)=>setDialog(()=>type=v.first)),
        const SizedBox(height:12),TextField(controller:amountCtrl,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Nominal',prefixText:'Rp ',hintText:'Contoh: 10000')),
        const SizedBox(height:8),Text('Tanggal & waktu otomatis: ${DateFormat('dd MMM yyyy, HH:mm:ss').format(DateTime.now())}',style:Theme.of(ctx).textTheme.bodySmall),
        if(selected!=null)FutureBuilder<int>(future:SavingsDb.instance.getStudentBalance(selected!.id),builder:(c,s)=>Text('Saldo saat ini: ${rupiah(s.data??0)}',style:const TextStyle(fontWeight:FontWeight.w600))),
      ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Batal')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Simpan'))])));
    if(confirmed!=true)return;
    int? parsed;
    try { parsed=LedgerRules.parseRupiah(amountCtrl.text); } catch (_) {}
    if(selected==null||parsed==null){message('Pilih siswa dan nominal harus lebih dari Rp0.');return;}
    setState(()=>busy=true);
    try {await SavingsDb.instance.addTransaction(selected!,type,parsed,DateTime.now());await refresh();message('Transaksi tersimpan.');}
    catch(e){message(e.toString().contains('Saldo tidak mencukupi')?'Saldo siswa tidak mencukupi untuk penarikan.':'Transaksi gagal disimpan.');}
    finally{if(mounted)setState(()=>busy=false);}
  }

  Future<void> correctTransaction(SavingsTransaction t) async {
    final reason=TextEditingController();
    final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Batalkan transaksi ini?'),content:Column(mainAxisSize:MainAxisSize.min,children:[Text('${t.studentNameSnapshot} • ${t.type==TransactionType.deposit?'Menabung':'Diambil'} • ${rupiah(t.amount)}\n${DateFormat('dd/MM/yyyy HH:mm').format(t.dateTime)}\n\nTransaksi tidak dihapus, tetapi ditandai batal dan saldo akan dihitung ulang.'),const SizedBox(height:12),TextField(controller:reason,minLines:2,maxLines:3,decoration:const InputDecoration(labelText:'Alasan koreksi (wajib)',hintText:'Contoh: salah memasukkan nominal'))]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Kembali')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Batalkan transaksi'))]));
    if(yes!=true)return;
    try{await SavingsDb.instance.voidTransaction(t,reason.text.trim());await refresh();message('Transaksi dibatalkan. Catat transaksi pengganti jika diperlukan.');}catch(e){message('Tidak dapat membatalkan: ${e.toString()}');}
  }

  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Tabungan Siswa'),actions:[IconButton(onPressed:studentsPage,icon:const Icon(Icons.people_alt_outlined),tooltip:'Data siswa'),IconButton(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>AuditPage())),icon:const Icon(Icons.history),tooltip:'Log perubahan'),IconButton(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const ExportPage())),icon:const Icon(Icons.file_download_outlined),tooltip:'Ekspor laporan'),IconButton(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const DataSafetyPage())),icon:const Icon(Icons.shield_outlined),tooltip:'Backup & pencocokan saldo')]),
    body:RefreshIndicator(onRefresh:refresh,child:ListView(padding:const EdgeInsets.all(16),children:[
      Row(children:[Expanded(child:summary('Total menabung',rupiah(total['deposits']??0),const Color(0xFFE5EFE6))),const SizedBox(width:10),Expanded(child:summary('Total diambil',rupiah(total['withdrawals']??0),const Color(0xFFF2E8DD)))]),const SizedBox(height:10),summary('Saldo semua siswa',rupiah(balance),const Color(0xFFE8E9F1)),
      const SizedBox(height:16),FilledButton.icon(onPressed:busy?null:addTransaction,icon:const Icon(Icons.add_circle_outline),label:const Text('Catat transaksi'),style:FilledButton.styleFrom(padding:const EdgeInsets.symmetric(vertical:16))),
      const SizedBox(height:8),OutlinedButton.icon(onPressed:studentsPage,icon:const Icon(Icons.people_outline),label:Text('Kelola siswa (${students.length})')),const SizedBox(height:8),OutlinedButton.icon(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const ExportPage())),icon:const Icon(Icons.file_download_outlined),label:const Text('Ekspor laporan Word / Excel')),const SizedBox(height:8),OutlinedButton.icon(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const DataSafetyPage())),icon:const Icon(Icons.shield_outlined),label:const Text('Backup data & pencocokan saldo')), 
      const SizedBox(height:18),Text('Transaksi terbaru',style:Theme.of(context).textTheme.titleMedium),const SizedBox(height:8),
      if(transactions.isEmpty)const Card(child:Padding(padding:EdgeInsets.all(20),child:Text('Belum ada transaksi.')))
      else ...transactions.take(50).map((t){final dep=t.type==TransactionType.deposit;return Card(child:ListTile(leading:CircleAvatar(backgroundColor:dep?const Color(0xFFE5EFE6):const Color(0xFFF2E8DD),child:Icon(dep?Icons.south_west:Icons.north_east)),title:Text(t.studentNameSnapshot),subtitle:Text('${t.classSnapshot} • ${DateFormat('dd/MM/yy HH:mm').format(t.dateTime)}'),trailing:Text('${dep?'+':'−'}${rupiah(t.amount)}',style:TextStyle(fontWeight:FontWeight.w600,color:dep?Colors.green.shade800:Colors.brown.shade700)),onTap:()=>showTransactionDetails(t)));}),
      const SizedBox(height:8),Text('Ketuk transaksi untuk melihat detail dan koreksi.',style:Theme.of(context).textTheme.bodySmall),
    ])));

  Future<void> showTransactionDetails(SavingsTransaction t) async {
    final active=await SavingsDb.instance.getTransactions(includeVoided:true);
    final current=active.where((x)=>x.id==t.id).firstOrNull;
    if(!mounted||current==null)return;
    showModalBottomSheet(context:context,showDragHandle:true,builder:(ctx)=>Padding(padding:const EdgeInsets.all(20),child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Detail transaksi',style:Theme.of(ctx).textTheme.titleLarge),const SizedBox(height:12),Text('Siswa: ${t.studentNameSnapshot} (${t.classSnapshot})'),Text('Jenis: ${t.type==TransactionType.deposit?'Menabung':'Penarikan'}'),Text('Nominal: ${rupiah(t.amount)}'),Text('Waktu: ${DateFormat('dd MMM yyyy HH:mm:ss').format(t.dateTime)}'),const SizedBox(height:12),SizedBox(width:double.infinity,child:FilledButton.tonalIcon(onPressed:()=>Navigator.pop(ctx),icon:const Icon(Icons.close),label:const Text('Tutup'))),if(!current.voided)SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:(){Navigator.pop(ctx);correctTransaction(t);},icon:const Icon(Icons.undo),label:const Text('Koreksi / batalkan transaksi'))])));
  }
  Widget summary(String label,String value,Color color)=>Card(color:color,child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(label,style:const TextStyle(fontSize:12)),const SizedBox(height:6),Text(value,style:const TextStyle(fontWeight:FontWeight.bold,fontSize:17))])));
}

class StudentListPage extends StatefulWidget {
  final List<Student> initial; final NumberFormat money; final Future<void> Function() onChanged;
  final Future<void> Function({Student? student}) onEdit; final Future<void> Function(Student) onArchive;
  const StudentListPage({super.key,required this.initial,required this.money,required this.onChanged,required this.onEdit,required this.onArchive});
  @override State<StudentListPage> createState()=>_StudentListPageState();
}
class _StudentListPageState extends State<StudentListPage>{late List<Student> list;bool showInactive=false;
  @override void initState(){super.initState();list=widget.initial;}
  Future<void> reload()async{list=await SavingsDb.instance.getStudents(includeInactive:true);if(mounted)setState((){});}
  @override Widget build(BuildContext context){final filtered=list.where((s)=>showInactive||s.active).toList();return Scaffold(appBar:AppBar(title:const Text('Data siswa'),actions:[IconButton(onPressed:()=>widget.onEdit(),icon:const Icon(Icons.person_add),tooltip:'Tambah')]),body:Column(children:[SwitchListTile(title:const Text('Tampilkan siswa nonaktif'),value:showInactive,onChanged:(v)=>setState(()=>showInactive=v)),Expanded(child:filtered.isEmpty?const Center(child:Text('Belum ada siswa.')):ListView.builder(itemCount:filtered.length,itemBuilder:(ctx,i){final s=filtered[i];return Card(margin:const EdgeInsets.symmetric(horizontal:12,vertical:4),child:ListTile(title:Text(s.name),subtitle:Text('${s.className}${s.active?'':' • Nonaktif'}'),trailing:PopupMenuButton<String>(onSelected:(v)async{if(v=='edit')await widget.onEdit(student:s);if(v=='archive')await widget.onArchive(s);await reload();await widget.onChanged();},itemBuilder:(_)=>[if(s.active)const PopupMenuItem(value:'edit',child:Text('Edit nama/kelas')),if(s.active)const PopupMenuItem(value:'archive',child:Text('Nonaktifkan'))]),onTap:()=>showBalance(s)));})])]);}
  Future<void> showBalance(Student s)async{final b=await SavingsDb.instance.getStudentBalance(s.id);if(!mounted)return;showDialog(context:context,builder:(ctx)=>AlertDialog(title:Text(s.name),content:Text('Kelas: ${s.className}\nSaldo saat ini: ${widget.money.format(b)}'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Tutup'))]));}
}

class AuditPage extends StatelessWidget { AuditPage({super.key}); final Future<List<AuditEntry>> entries=SavingsDb.instance.getAudit();
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Log perubahan')),body:FutureBuilder<List<AuditEntry>>(future:entries,builder:(ctx,s){if(!s.hasData)return const Center(child:CircularProgressIndicator());final list=s.data!;if(list.isEmpty)return const Center(child:Text('Belum ada log.'));return ListView.builder(itemCount:list.length,itemBuilder:(ctx,i){final e=list[i];return Card(child:ListTile(title:Text(e.action),subtitle:Text(e.details),trailing:Text(DateFormat('dd/MM/yy HH:mm').format(e.at),style:Theme.of(ctx).textTheme.bodySmall)));});}));}

extension FirstOrNullExtension<T> on Iterable<T>{T? get firstOrNull=>isEmpty?null:first;}

class ExportPage extends StatefulWidget { const ExportPage({super.key}); @override State<ExportPage> createState()=>_ExportPageState(); }
class _ExportPageState extends State<ExportPage>{ DateTime start=DateTime(DateTime.now().year,DateTime.now().month,1); DateTime end=DateTime.now(); bool loading=false;
String dateText(DateTime d)=>'${d.day.toString().padLeft(2,'0')}/${d.month.toString().padLeft(2,'0')}/${d.year}';
Future<void> choose(bool isStart)async{final selected=await showDatePicker(context:context,initialDate:isStart?start:end,firstDate:DateTime(2000),lastDate:DateTime(2100));if(selected!=null)setState(()=>isStart?start=selected:end=selected);}
Future<void> make(bool word)async{if(start.isAfter(end)){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Tanggal awal tidak boleh setelah tanggal akhir.')));return;}setState(()=>loading=true);try{final file=word?await ExportService.createWord(start,end):await ExportService.createExcel(start,end);if(!mounted)return;await ExportService.shareFile(file);}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Ekspor gagal: $e')));}finally{if(mounted)setState(()=>loading=false);}}
@override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Ekspor laporan')),body:ListView(padding:const EdgeInsets.all(16),children:[const Text('Pilih rentang tanggal transaksi. File dibuat tanpa menghapus atau mengubah catatan di aplikasi.',style:TextStyle(fontSize:15)),const SizedBox(height:16),Card(child:Column(children:[ListTile(title:const Text('Tanggal awal'),subtitle:Text(dateText(start)),trailing:const Icon(Icons.calendar_month),onTap:()=>choose(true)),const Divider(height:1),ListTile(title:const Text('Tanggal akhir'),subtitle:Text(dateText(end)),trailing:const Icon(Icons.calendar_month),onTap:()=>choose(false))])),const SizedBox(height:16),FilledButton.icon(onPressed:loading?null:()=>make(false),icon:const Icon(Icons.table_chart),label:const Text('Buat & bagikan Excel (.xlsx)')),const SizedBox(height:8),OutlinedButton.icon(onPressed:loading?null:()=>make(true),icon:const Icon(Icons.description_outlined),label:const Text('Buat & bagikan Word (.docx)')),if(loading)...[const SizedBox(height:20),const Center(child:CircularProgressIndicator()),const Center(child:Text('Menyiapkan file...'))],const SizedBox(height:16),const Card(child:Padding(padding:EdgeInsets.all(14),child:Text('Excel berisi sheet Transaksi dan Saldo Siswa. Word berisi ringkasan periode, transaksi, dan saldo seluruh siswa. File dibagikan melalui menu berbagi Android sehingga dapat disimpan ke perangkat atau dikirim.')))]));}


class DataSafetyPage extends StatefulWidget { const DataSafetyPage({super.key}); @override State<DataSafetyPage> createState()=>_DataSafetyPageState(); }
class _DataSafetyPageState extends State<DataSafetyPage> {
  bool busy=false; final cash=TextEditingController(); final notes=TextEditingController();
  final money=NumberFormat.currency(locale:'id_ID',symbol:'Rp ',decimalDigits:0);
  Future<void> backup() async {setState(()=>busy=true);try{final f=await BackupService.createBackup();if(!mounted)return;await BackupService.shareBackup(f);msg('Backup dibuat. Pastikan file disimpan di lokasi lain.');}catch(e){msg('Backup gagal: $e');}finally{if(mounted)setState(()=>busy=false);}}
  Future<void> restore() async {final file=await BackupService.chooseBackup();if(file==null)return;if(!mounted)return;final confirm=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Pulihkan backup?'),content:const Text('Data saat ini akan diganti dengan isi backup. Sistem akan membuat salinan keamanan data saat ini sebelum pemulihan. Pastikan file backup benar.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Batal')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Pulihkan'))]));if(confirm!=true)return;setState(()=>busy=true);try{await BackupService.restoreFrom(file);msg('Pemulihan selesai.');}catch(e){msg('Restore gagal; data sebelumnya dipulihkan jika memungkinkan. $e');}finally{if(mounted)setState(()=>busy=false);}}
  Future<void> reconcile() async {int? amount; try { amount=LedgerRules.parseNonnegativeRupiah(cash.text); } catch (_) {} if(amount==null){msg('Masukkan nominal uang fisik yang valid.');return;}setState(()=>busy=true);try{await SavingsDb.instance.saveReconciliation(amount,notes.text);cash.clear();notes.clear();await loadHistory();msg('Pencocokan saldo tersimpan.');}catch(e){msg('Gagal menyimpan pencocokan: $e');}finally{if(mounted)setState(()=>busy=false);}}
  void msg(String m){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(m)));}
  Future<void> loadHistory()async{if(mounted)setState((){});}
  @override Widget build(BuildContext context){return Scaffold(appBar:AppBar(title:const Text('Keamanan data & saldo')),body:ListView(padding:const EdgeInsets.all(16),children:[Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Backup database',style:Theme.of(context).textTheme.titleMedium),const SizedBox(height:8),const Text('Buat salinan database lengkap, termasuk data siswa, transaksi, dan log. Simpan salinan di luar HP ini (misalnya Drive atau flashdisk).'),const SizedBox(height:12),FilledButton.icon(onPressed:busy?null:backup,icon:const Icon(Icons.backup_outlined),label:const Text('Buat & bagikan backup')),const SizedBox(height:8),OutlinedButton.icon(onPressed:busy?null:restore,icon:const Icon(Icons.restore),label:const Text('Pulihkan dari file backup'))])),const SizedBox(height:12),Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Pencocokan uang fisik',style:Theme.of(context).textTheme.titleMedium),const SizedBox(height:8),const Text('Hitung uang tunai sebenarnya, lalu bandingkan dengan saldo sistem. Pencocokan hanya menyimpan hasil dan tidak mengubah transaksi.'),const SizedBox(height:12),TextField(controller:cash,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Jumlah uang fisik (Rp)',prefixText:'Rp ')),const SizedBox(height:8),TextField(controller:notes,maxLines:2,decoration:const InputDecoration(labelText:'Catatan (opsional)',hintText:'Misalnya: pencocokan akhir hari')),const SizedBox(height:12),FilledButton(onPressed:busy?null:reconcile,child:const Text('Simpan pencocokan'))])),const SizedBox(height:12),FutureBuilder<List<Map<String,Object?>>>(future:SavingsDb.instance.getReconciliations(),builder:(ctx,s){if(!s.hasData)return const Center(child:CircularProgressIndicator());final list=s.data!;if(list.isEmpty)return const Card(child:Padding(padding:EdgeInsets.all(14),child:Text('Belum ada catatan pencocokan saldo.')));return Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Riwayat pencocokan',style:Theme.of(context).textTheme.titleMedium),...list.take(20).map((r){final d=DateTime.parse(r['created_at'] as String);final diff=r['difference'] as int;return ListTile(dense:true,title:Text('Selisih: ${money.format(diff)}',style:TextStyle(color:diff==0?Colors.green:Colors.deepOrange,fontWeight:FontWeight.bold)),subtitle:Text('Sistem ${money.format(r['app_balance'])} • Fisik ${money.format(r['cash_counted'])}\n${DateFormat('dd/MM/yyyy HH:mm').format(d)}${(r['notes'] as String).isNotEmpty?'\n${r['notes']}':''}'));})])));} ),if(busy)...[const SizedBox(height:12),const Center(child:CircularProgressIndicator())],const SizedBox(height:12),const Text('Catatan keamanan: file backup tidak dienkripsi. Jangan bagikan kepada pihak yang tidak berwenang. Simpan backup berkala dan uji pemulihan sebelum bergantung pada backup tersebut.',style:TextStyle(fontSize:12))]));}
}
