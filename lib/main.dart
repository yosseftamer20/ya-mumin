import 'dart:async';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:file_picker/file_picker.dart';
import 'audio_trimmer.dart';
import 'service.dart';
import 'store.dart';

// ---------- الثيم الجديد (يا مؤمن) ----------
// خلفية أزرق داكن #0A1A2F مع لمسات ذهبية #D4AF37
class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) {
    const gold = Color(0xFFD4AF37);
    const navy = Color(0xFF0A1A2F);
    final scheme = ColorScheme.fromSeed(
      seedColor: gold,
      brightness: Brightness.dark,
    ).copyWith(primary: gold, secondary: gold);
    return MaterialApp(
      title: 'يا مؤمن',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: scheme,
        scaffoldBackgroundColor: navy,
        appBarTheme: const AppBarTheme(
          backgroundColor: gold,
          foregroundColor: navy,
          elevation: 0,
        ),
        cardTheme: const CardThemeData(
          color: Color(0xFF1A2A3F),
          elevation: 4,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(16)),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF1A2A3F),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: gold),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: gold),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: gold, width: 2),
          ),
          labelStyle: TextStyle(color: gold),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: gold,
          indicatorColor: navy.withValues(alpha: 0.15),
          labelTextStyle: const WidgetStatePropertyAll(
            TextStyle(color: navy, fontWeight: FontWeight.w600),
          ),
          iconTheme: const WidgetStatePropertyAll(
            IconThemeData(color: navy),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: gold,
            foregroundColor: navy,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        textTheme: const TextTheme(
          titleMedium: TextStyle(color: Colors.white, fontSize: 18),
          titleLarge: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
          headlineMedium: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold),
        ),
      ),
      builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
      home: const Home(),
    );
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
    WidgetsBinding.instance.addPostFrameCallback((_) => _onPending());
    load();
    timer = Timer.periodic(const Duration(seconds: 30), (_) => setState(() {}));
  }

  void _onPending() {
    final p = pending.value;
    if (p == null || !mounted) return;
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

  Future<void> mark(String dk, String p, String? place) async {
    await markPrayed(dk, p, place: place);
    log = await Store.getLog();
    if (mounted) setState(() {});
  }

  String dur(Duration d) {
    final h = d.inHours, m = d.inMinutes % 60;
    return h > 0 ? '$h ساعة و$m دقيقة' : '$m دقيقة';
  }

  Widget todayPage() {
    if (today.isEmpty) return const Center(child: CircularProgressIndicator());
    final now = DateTime.now();
    final dk = dayKey(now);
    String? next;
    for (final p in prayers) {
      if (today[p]!.isAfter(now)) {
        next = p;
        break;
      }
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (approx)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                'مش قادر أحدد موقعك، المواعيد تقريبية للقاهرة. فعّل الموقع من الإعدادات.',
                style: TextStyle(color: Colors.white70),
              ),
            ),
          ),
        if (next != null)
          Card(
            color: Theme.of(context).colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'الصلاة الجاية: ${prayerNames[next]} بعد ${dur(today[next]!.difference(now))}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
          ),
        for (final p in prayers) tile(p, dk, now),
      ],
    );
  }

  Widget tile(String p, String dk, DateTime now) {
    final e = log['$dk|$p'] as Map?;
    final t = today[p]!;
    final prayed = e?['prayedAt'] != null;
    String sub;
    if (prayed) {
      final d = DateTime.parse(e!['prayedAt']).difference(t).inMinutes;
      sub = '✔ ${placeAr(e['place'])} · ${d <= 0 ? 'في أول الوقت' : 'بعد $d دقيقة من الأذان'}';
    } else if (t.isBefore(now)) {
      sub = 'عدّى ${now.difference(t).inMinutes} دقيقة ولسه ما سجلتش';
    } else {
      sub = 'لسه ما جاش وقتتها';
    }
    return Card(
      child: ListTile(
        leading: Text(
          fmt(t),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: Colors.white),
        ),
        title: Text(
          prayerNames[p]!,
          style: const TextStyle(color: Colors.white),
        ),
        subtitle: Text(
          sub,
          style: TextStyle(color: Colors.white70),
        ),
        trailing: e?['place'] != null
            ? null
            : PopupMenuButton<String>(
                child: Chip(label: Text(prayed ? 'المكان؟' : 'صليت')),
                onSelected: (v) => mark(dk, p, v == 'none' ? null : v),
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'mosque', child: Text('🕌 في المسجد')),
                  const PopupMenuItem(value: 'home', child: Text('🏠 في البيت')),
                  if (!prayed) const PopupMenuItem(value: 'none', child: Text('صليت (من غير تحديد)')),
                ],
              ),
      ),
    );
  }

  Widget trackPage() {
    final now = DateTime.now();
    int total = 0, prayed = 0, mosque = 0, home = 0, onTime = 0, delaySum = 0;
    final days = <Widget>[];
    for (var i = 0; i < 7; i++) {
      final day = DateTime(now.year, now.month, now.day - i);
      final dk = dayKey(day);
      final times = timesFor(day, loc.$1, loc.$2);
      final lines = <Widget>[];
      for (final p in prayers) {
        final t = times[p]!;
        if (!t.isBefore(now)) continue;
        total++;
        final e = log['$dk|$p'] as Map?;
        String s;
        if (e?['prayedAt'] != null) {
          prayed++;
          final d = DateTime.parse(e!['prayedAt']).difference(t).inMinutes;
          final delay = d < 0 ? 0 : d;
          delaySum += delay;
          if (delay <= lateAfterMin) onTime++;
          if (e['place'] == 'mosque') mosque++;
          if (e['place'] == 'home') home++;
          s = '✔ ${placeAr(e['place'])} · ${delay == 0 ? 'أول الوقت' : 'اتأخرت $delay د'}';
        } else {
          s = '✖ ما اتسجلتش';
        }
        lines.add(Text(
          '${prayerNames[p]}: $s',
          style: TextStyle(color: Colors.white70),
        ));
      }
      if (lines.isNotEmpty) {
        final avg = prayed == 0 ? 0 : (delaySum / prayed).round();
        days.add(Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(i == 0 ? 'النهاردة' : i == 1 ? 'إمبارح' : dk,
                    style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
              const SizedBox(height: 6),
              ...lines,
            ),
          ));
      }
    }
    final avg = prayed == 0 ? 0 : (delaySum / prayed).round();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: Theme.of(context).colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('آخر 7 أيام', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Text('سجّلت $prayed من $total صلاة', style: TextStyle(color: Colors.white70)),
                Text('في أول الوقت (خلال $lateAfterMin د): $onTime', style: TextStyle(color: Colors.white70)),
                Text('في المسجد: $mosque · في البيت: $home', style: TextStyle(color: Colors.white70)),
                Text('متوسط التأخير: $avg دقيقة', style: TextStyle(color: Colors.white70)),
              ],
            ),
          ));
      ...days;
    }
  }

  Widget settingsPage() => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const MsgEditor(0, 'قبل الصلاة بـ10 دقايق'),
          const MsgEditor(1, 'قبل الصلاة بـ5 دقايق'),
          const MsgEditor(2, 'بعد الصلاة بـ5 دقايق (لو ما سجلتش)'),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: () async {
              await load();
              if (mounted) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(const SnackBar(content: Text('اتحدّثت المواعيد والتنبيهات')));
              }
            },
            icon: const Icon(Icons.refresh),
            label: const Text('حدّث الموقع والتنبيهات'),
          ),
          const SizedBox(height: 8),
          const Text(
            'بعد الصلاة بـ20 دقيقة هيجيلك استبيان: صليت في المسجد ولا في البيت؟',
            style: TextStyle(fontSize: 13, color: Colors.white70),
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final pages = [todayPage(), trackPage(), settingsPage()];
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
}

class MsgEditor extends StatefulWidget {
  final int kind; // 0,1,2
  final String label;
  const MsgEditor(this.kind, this.label, {super.key});
  @override
  State<MsgEditor> createState() => _MsgEditorState();
}

class _MsgEditorState extends State<MsgEditor> {
  final c = TextEditingController();
  final player = AudioPlayer();
  String? audioPath;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    c.text = await Store.msg(widget.kind);
    audioPath = await Store.audio(widget.kind);
    if (mounted) setState(() => loading = false);
  }

  @override
  void dispose() {
    c.dispose();
    player.dispose();
    super.dispose();
  }

  // ---------- رفع ملف صوتي ----------
  Future<void> pickAudio() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.audio,
      allowedExtensions: ['mp3', 'wav', 'ogg'],
    );
    if (result == null) return;

    final selectedFile = result.files.single;
    if (selectedFile.path == null) return;

    // فتح شاشة قص الصوت
    final trimmed = await Navigator.push<String?>(
      context,
      MaterialPageRoute(
        builder: (_) => AudioTrimmerPage(sourcePath: selectedFile.path!),
      ),
    );

    if (trimmed != null) {
      await Store.setAudio(widget.kind, trimmed);
      setState(() => audioPath = trimmed);
    }
  }

  Future<void> playAudio() async {
    if (audioPath != null && File(audioPath!).existsSync()) {
      await player.play(DeviceFileSource(audioPath!));
    }
  }

  Future<void> removeAudio() async {
    if (audioPath != null) {
      try {
        await File(audioPath!).delete();
      } catch (_) {}
    }
    await Store.setAudio(widget.kind, null);
    setState(() => audioPath = null);
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.label, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
            const SizedBox(height: 8),
            TextField(
              controller: c,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                labelText: 'الكلمة المكتوبة',
              ),
              style: TextStyle(color: Colors.white),
              onChanged: (v) => Store.setMsg(widget.kind, v),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                FilledButton.tonalIcon(
                  onPressed: pickAudio,
                  icon: const Icon(Icons.file_upload),
                  label: const Text('رفع مقطع صوتي'),
                ),
                if (audioPath != null) ...[
                  OutlinedButton.icon(
                    onPressed: playAudio,
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('سمّع'),
                  ),
                  IconButton(
                    onPressed: removeAudio,
                    icon: const Icon(Icons.delete_outline),
                    color: Colors.red,
                  ),
                ],
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class AlertPage extends StatefulWidget {
  final String payload; // تاريخ|الصلاة|النوع
  const AlertPage(this.payload, {super.key});
  @override
  State<AlertPage> createState() => _AlertPageState();
}

class _AlertPageState extends State<AlertPage> {
  late final List<String> parts = widget.payload.split('|');
  late final String dk = parts[0], pr = parts[1];
  late final int kind = int.tryParse(parts[2]) ?? 0;
  final player = AudioPlayer();
  String msg = '';
  String? audio;

  @override
  void initState() {
    super.initState();
    _initAudio();
  }

  Future<void> _initAudio() async {
    String? customMsg;
    String? customAudio;
    if (kind == 0 || kind == 1) {
      final alertKey = '$dk|$pr|$kind';
      final custom = await Store.getCustomAlert(alertKey);
      customMsg = custom['message'];
      customAudio = custom['audio'];
    }

    if (customMsg != null) {
      msg = customMsg;
    } else if (kind <= 2) {
      msg = await Store.msg(kind);
    } else if (kind == 3) {
      msg = 'في المسجد ولا في البيت؟';
    } else {
      msg = 'حان وقت الصلاة، قوم صلّي';
    }

    audio = customAudio ?? await Store.audio(kind);

    if (mounted) setState(() {});
    play();
  }

  Future<void> play() async {
    if (audio != null && File(audio!).existsSync()) {
      await player.play(DeviceFileSource(audio!));
    }
  }

  @override
  void dispose() {
    player.dispose();
    super.dispose();
  }

  Future<void> done(String? place) async {
    await markPrayed(dk, pr, place: place);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final name = prayerNames[pr] ?? '';
    final title = [
      'قبل $name بـ10 دقايق',
      'قبل $name بـ5 دقايق',
      'عدّى 5 دقايق على $name',
      'صليت $name فين؟',
      'حان وقت $name',
    ][kind.clamp(0, 4)];

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('🕌', style: Theme.of(context).textTheme.displayLarge),
              const SizedBox(height: 16),
              Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 12),
              Text(msg, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 32),
              if (audio != null)
                TextButton.icon(
                  onPressed: play,
                  icon: const Icon(Icons.replay),
                  label: const Text('سمّع تاني'),
                ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => done('mosque'),
                  child: const Text('🕌 صليت في المسجد'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonal(
                  onPressed: () => done('home'),
                  child: const Text('🏠 صليت في البيت'),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('إغلاق'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}