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

class _HomeState extends State<Home> {
  int tab = 0;
  Map<String, DateTime> today = {};
  
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    await refreshLocation();
    final loc = await Store.loadLoc();
    if (mounted) {
      setState(() {
        today = timesFor(DateTime.now(), loc.$1, loc.$2);
      });
    }
    await scheduleAll();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [_todayPage(), _settingsPage()];
    return Scaffold(
      appBar: AppBar(title: const Text('يا مؤمن 🕌')),
      body: pages[tab == 0 ? 0 : 1],
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.access_time), label: 'اليوم'),
          NavigationDestination(icon: Icon(Icons.settings), label: 'الإعدادات'),
        ],
      ),
    );
  }

  Widget _todayPage() {
    if (today.isEmpty) return const Center(child: CircularProgressIndicator());
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (var p in prayers)
          Card(
            child: ListTile(
              title: Text(prayerNames[p]!),
              leading: Text(fmt(today[p]!)),
              trailing: ElevatedButton(onPressed: () {}, child: const Text('صليت')),
            ),
          ),
      ],
    );
  }

  Widget _settingsPage() => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      for (var i = 0; i < 3; i++) MsgEditor(i, ['تنبيه قبل بـ10', 'تنبيه قبل بـ5', 'تنبيه بعد بـ5'][i]),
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
  void initState() {
    super.initState();
    Store.msg(widget.kind).then((v) => setState(() => c.text = v));
    Store.audio(widget.kind).then((v) => setState(() => path = v));
  }

  Future<void> _pick() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.audio);
    if (r != null && r.files.single.path != null) {
      if (!mounted) return;
      final trimmed = await Navigator.push<String>(
        context, 
        MaterialPageRoute(builder: (_) => AudioTrimmerPage(sourcePath: r.files.single.path!))
      );
      if (trimmed != null) {
        await Store.setAudio(widget.kind, trimmed);
        setState(() => path = trimmed);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.label, style: const TextStyle(fontWeight: FontWeight.bold)),
          TextField(
            controller: c,
            decoration: const InputDecoration(hintText: 'اكتب رسالة التنبيه'),
            onChanged: (v) => Store.setMsg(widget.kind, v),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              ElevatedButton.icon(onPressed: _pick, icon: const Icon(Icons.upload), label: const Text('رفع وقص صوت')),
              if (path != null) const Padding(padding: EdgeInsets.only(right: 8), child: Icon(Icons.check_circle, color: Colors.green)),
            ],
          ),
        ],
      ),
    ),
  );
}

class AlertPage extends StatelessWidget {
  final String payload;
  const AlertPage(this.payload, {super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('🕌 حان وقت الصلاة', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
          const SizedBox(height: 20),
          ElevatedButton(onPressed: () => Navigator.pop(context), child: const Text('إغلاق')),
        ],
      ),
    ),
  );
}
