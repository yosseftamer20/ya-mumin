import 'dart:async';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'audio_trimmer.dart';
import 'service.dart';
import 'store.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initNotifications();
  final details = await plugin.getNotificationAppLaunchDetails();
  if ((details?.didNotificationLaunchApp ?? false) && (details?.notificationResponse?.payload != null)) {
    pending.value = details!.notificationResponse!.payload;
  }
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) {
    const gold = Color(0xFFD4AF37);
    const navy = Color(0xFF0A1A2F);
    return MaterialApp(
      title: 'يا مؤمن',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(seedColor: gold, brightness: Brightness.dark).copyWith(primary: gold, secondary: gold),
        scaffoldBackgroundColor: navy,
        appBarTheme: const AppBarTheme(backgroundColor: gold, foregroundColor: navy, elevation: 0),
        cardTheme: const CardThemeData(color: Color(0xFF1A2A3F), elevation: 4),
      ),
      builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
      home: const Home(),
    );
  }
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  int tab = 0;
  Map<String, DateTime> today = {};
  Map<String, dynamic> log = {};
  (double, double) loc = (30.0444, 31.2357);
  bool approx = false;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    pending.addListener(_onPending);
    load();
    timer = Timer.periodic(const Duration(seconds: 30), (_) => setState(() {}));
  }

  void _onPending() {
    if (pending.value == null || !mounted) return;
    final p = pending.value!;
    pending.value = null;
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => AlertPage(p)));
  }

  @override
  void dispose() {
    pending.removeListener(_onPending);
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    super.dispose();
  }

  Future<void> load() async {
    final ok = await refreshLocation();
    loc = await Store.loadLoc();
    approx = !ok;
    today = timesFor(DateTime.now(), loc.$1, loc.$2);
    log = await Store.getLog();
    if (mounted) setState(() {});
    await scheduleAll();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [_todayPage(), _trackPage(), _settingsPage()];
    return Scaffold(
      appBar: AppBar(title: const Text('يا مؤمن 🕌')),
      body: pages[tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.access_time), label: 'اليوم'),
          NavigationDestination(icon: Icon(Icons.insights), label: 'المتابعة'),
          NavigationDestination(icon: Icon(Icons.settings), label: 'الإعدادات'),
        ],
      ),
    );
  }

  Widget _todayPage() {
    if (today.isEmpty) return const Center(child: CircularProgressIndicator());
    final now = DateTime.now();
    final dk = dayKey(now);
    String? next;
    for (final p in prayers) { if (today[p]!.isAfter(now)) { next = p; break; } }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (approx) const Card(child: Padding(padding: EdgeInsets.all(12), child: Text('المواعيد تقريبية للقاهرة. فعّل الموقع من الإعدادات.'))),
        if (next != null) Card(color: Theme.of(context).colorScheme.primaryContainer, child: Padding(padding: const EdgeInsets.all(16), child: Text('الصلاة الجاية: ${prayerNames[next]}'))),
        for (final p in prayers) _tile(p, dk, now),
      ],
    );
  }

  Widget _tile(String p, String dk, DateTime now) {
    final e = log['$dk|$p'] as Map?;
    final t = today[p]!;
    final prayed = e?['prayedAt'] != null;
    return Card(
      child: ListTile(
        leading: Text(fmt(t), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        title: Text(prayerNames[p]!),
        subtitle: Text(prayed ? '✔ تم التسجيل' : (t.isBefore(now) ? 'فاتت' : 'لم يحن وقتها')),
        trailing: prayed ? null : ElevatedButton(onPressed: () => markPrayed(dk, p, place: 'home').then((_) => load()), child: const Text('صليت')),
      ),
    );
  }

  Widget _trackPage() => const Center(child: Text('صفحة المتابعة', style: TextStyle(color: Colors.white)));

  Widget _settingsPage() => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      for (var i = 0; i < 3; i++) MsgEditor(i, ['قبل بـ10', 'قبل بـ5', 'بعد بـ5'][i]),
    ],
  );
}

class MsgEditor extends StatefulWidget {
  final int kind;
  final String label;
  const MsgEditor(this.kind, this.label, {super.key});
  @override
  State<MsgEditor> createState() => _MsgEditorState();
}

class _MsgEditorState extends State<MsgEditor> {
  final c = TextEditingController();
  String? path;
  @override
  void initState() { super.initState(); Store.msg(widget.kind).then((v) => c.text = v); Store.audio(widget.kind).then((v) => setState(() => path = v)); }

  Future<void> _pick() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.audio);
    if (r != null && r.files.single.path != null) {
      final trimmed = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => AudioTrimmerPage(sourcePath: r.files.single.path!)));
      if (trimmed != null) { await Store.setAudio(widget.kind, trimmed); setState(() => path = trimmed); }
    }
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(children: [
        TextField(controller: c, decoration: InputDecoration(labelText: widget.label), onChanged: (v) => Store.setMsg(widget.kind, v)),
        Row(children: [
          ElevatedButton(onPressed: _pick, child: const Text('رفع صوت')),
          if (path != null) const Icon(Icons.check, color: Colors.green),
        ]),
      ]),
    ),
  );
}

class AlertPage extends StatelessWidget {
  final String payload;
  const AlertPage(this.payload, {super.key});
  @override
  Widget build(BuildContext context) => Scaffold(body: Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
    const Text('🕌 حان وقت الصلاة', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
    const SizedBox(height: 20),
    ElevatedButton(onPressed: () => Navigator.pop(context), child: const Text('إغلاق')),
  ])));
}
