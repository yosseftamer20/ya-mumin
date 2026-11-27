import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

const prayers = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];
const prayerNames = {
  'fajr': 'الفجر',
  'dhuhr': 'الظهر',
  'asr': 'العصر',
  'maghrib': 'المغرب',
  'isha': 'العشاء',
};
const defaultMsgs = [
  'الصلاة قربت، جهّز نفسك',
  'يلا قوم توضّى، فاضل 5 دقايق',
  'صليت؟ ما تأخرش الصلاة',
];
const lateAfterMin = 30;

String dayKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String fmt(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

String placeAr(dynamic p) =>
    p == 'mosque' ? 'في المسجد' : p == 'home' ? 'في البيت' : 'المكان مش محدد';

class Store {
  static Future<SharedPreferences> _p() async {
    final p = await SharedPreferences.getInstance();
    await p.reload();
    return p;
  }

  // سجل الصلوات: مفتاحه "تاريخ|اسم الصلاة"
  static Future<Map<String, dynamic>> getLog() async {
    final s = (await _p()).getString('log');
    return s == null ? {} : Map<String, dynamic>.from(jsonDecode(s));
  }

  static Future<void> log(String dk, String pr,
      {String? place, DateTime? at}) async {
    final m = await getLog();
    final k = '$dk|$pr';
    final e = Map<String, dynamic>.from(m[k] ?? {});
    e['prayedAt'] ??= (at ?? DateTime.now()).toIso8601String();
    if (place != null) e['place'] = place;
    m[k] = e;
    await (await _p()).setString('log', jsonEncode(m));
  }

  // الرسائل المكتوبة (0 = قبل بـ10، 1 = قبل بـ5، 2 = بعد بـ5)
  static Future<String> msg(int kind) async =>
      (await _p()).getString('msg_$kind') ?? defaultMsgs[kind];
  static Future<void> setMsg(int kind, String v) async =>
      (await _p()).setString('msg_$kind', v);

  // تخصيص التنبيهات للصلوات الفردية (المفتاح = تاريخ|صلاة|نوع)
  static Future<void> setCustomAlert(String key, String message, String? audioPath) async {
    final p = await _p();
    await p.setString('custom_msg_$key', message);
    if (audioPath != null) {
      await p.setString('custom_audio_$key', audioPath);
    } else {
      await p.remove('custom_audio_$key');
    }
  }

  static Future<Map<String, String?>> getCustomAlert(String key) async {
    final p = await _p();
    return {
      'message': p.getString('custom_msg_$key'),
      'audio': p.getString('custom_audio_$key'),
    };
  }

  // الرسائل الصوتية (للإشعارات العادية)
  static Future<String?> audio(int kind) async =>
      (await _p()).getString('audio_$kind');
  static Future<void> setAudio(int kind, String? path) async {
    final p = await _p();
    path == null ? await p.remove('audio_$kind') : await p.setString('audio_$kind', path);
  }

  // رفع ملف صوتي من الجهاز
  static Future<String?> pickAudioFile() async {
    return null; // يتم تنفيذها في الواجهة مباشرة
  }

  // الموقع (القاهرة لو مفيش)
  static Future<void> saveLoc(double lat, double lng) async =>
      (await _p()).setStringList('loc', ['$lat', '$lng']);
  static Future<(double, double)> loadLoc() async {
    final l = (await _p()).getStringList('loc');
    if (l == null) return (30.0444, 31.2357);
    return (double.parse(l[0]), double.parse(l[1]));
  }
}