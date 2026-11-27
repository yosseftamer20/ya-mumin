import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:geolocator/geolocator.dart';
import 'package:timezone/timezone.dart' as tz;
import 'store.dart';

final plugin = FlutterLocalNotificationsPlugin();
final pending = ValueNotifier<String?>(null);

const _r = math.pi / 180;
double _sin(double x) => math.sin(x * _r);
double _cos(double x) => math.cos(x * _r);
double _tan(double x) => math.tan(x * _r);
double _fix(double a, double b) {
  a = a - b * (a / b).floor();
  return a < 0 ? a + b : a;
}

double _jul(int y, int mo, int d) {
  if (mo <= 2) {
    y -= 1;
    mo += 12;
  }
  final a = (y / 100).floor();
  final b = 2 - a + (a / 4).floor();
  return (365.25 * (y + 4716)).floor() + (30.6001 * (mo + 1)).floor() + d + b - 1524.5;
}

(double, double) _sunPos(double j) {
  final dd = j - 2451545;
  final g = _fix(357.529 + .98560028 * dd, 360);
  final q = _fix(280.459 + .98564736 * dd, 360);
  final l = _fix(q + 1.915 * _sin(g) + .02 * _sin(2 * g), 360);
  final e = 23.439 - 3.6e-7 * dd;
  final ra = _fix(math.atan2(_cos(e) * _sin(l), _cos(l)) / _r / 15, 24);
  return (math.asin(_sin(e) * _sin(l)) / _r, q / 15 - ra);
}

Map<String, DateTime> timesFor(DateTime day, double lat, double lng) {
  final noon = DateTime(day.year, day.month, day.day, 12);
  final utcOff = noon.timeZoneOffset.inMinutes / 60.0;
  final jd = _jul(day.year, day.month, day.day) - lng / 360;

  double mid(double t) => _fix(12 - _sunPos(jd + t).$2, 24);
  double ang(double a, double t, bool ccw) {
    final d = _sunPos(jd + t).$1;
    final x = math.acos((-_sin(a) - _sin(d) * _sin(lat)) / (_cos(d) * _cos(lat))) / _r / 15;
    return mid(t) + (ccw ? -x : x);
  }

  double asr(double f, double t) {
    final d = _sunPos(jd + t).$1;
    return ang(-math.atan(1 / (f + _tan((lat - d).abs()))) / _r, t, false);
  }

  var f = 5.0, dh = 12.0, a = 13.0, mg = 18.0, i = 18.0;
  for (var k = 0; k < 2; k++) {
    final nf = ang(19.5, f / 24, true);
    final nd = mid(dh / 24);
    final na = asr(1, a / 24);
    final nm = ang(.833, mg / 24, false);
    final ni = ang(17.5, i / 24, false);
    f = nf;
    dh = nd;
    a = na;
    mg = nm;
    i = ni;
  }
  final sh = utcOff - lng / 15;
  final base = DateTime(day.year, day.month, day.day);
  DateTime at(double h) => base.add(Duration(seconds: ((h + sh) * 3600).round()));
  return {
    'fajr': at(f),
    'dhuhr': at(dh + 1 / 60),
    'asr': at(a),
    'maghrib': at(mg),
    'isha': at(i),
  };
}

Future<bool> refreshLocation() async {
  try {
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) return false;
    final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.low));
    await Store.saveLoc(p.latitude, p.longitude);
    return true;
  } catch (_) {
    return false;
  }
}

Future<void> initNotifications() async {
  const init = InitializationSettings(
    android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    iOS: DarwinInitializationSettings(),
  );
  await plugin.initialize(init,
      onDidReceiveNotificationResponse: onResponse,
      onDidReceiveBackgroundNotificationResponse: onBgResponse);
  final a = plugin.resolvePlatformSpecificImplementation<
      AndroidFlutterLocalNotificationsPlugin>();
  await a?.requestNotificationsPermission();
  await a?.requestExactAlarmsPermission();
  await a?.requestFullScreenIntentPermission();
}

int notifId(String dk, String pr, int kind) =>
    int.parse(dk.replaceAll('-', '')) * 100 + prayers.indexOf(pr) * 10 + kind;

@pragma('vm:entry-point')
void onBgResponse(NotificationResponse r) => onResponse(r);

Future<void> onResponse(NotificationResponse r) async {
  final parts = (r.payload ?? '').split('|');
  if (parts.length < 3) return;
  final dk = parts[0], pr = parts[1];
  switch (r.actionId) {
    case 'prayed':
      await markPrayed(dk, pr);
      break;
    case 'mosque':
      await markPrayed(dk, pr, place: 'mosque');
      break;
    case 'home':
      await markPrayed(dk, pr, place: 'home');
      break;
    case 'no':
      break;
    default:
      pending.value = r.payload;
  }
}

Future<void> markPrayed(String dk, String pr, {String? place}) async {
  await Store.log(dk, pr, place: place);
  await plugin.cancel(notifId(dk, pr, 2));
  if (place != null) await plugin.cancel(notifId(dk, pr, 3));
}

NotificationDetails _details(int kind, String? soundPath) {
  String? sound = soundPath;
  int stamp = 0;
  if (sound != null && File(sound).existsSync()) {
    stamp = File(sound).lastModifiedSync().millisecondsSinceEpoch;
  } else {
    sound = null;
  }
  final actions = kind == 2
      ? [const AndroidNotificationAction('prayed', 'صليت ✅')]
      : kind == 3
          ? [
              const AndroidNotificationAction('mosque', '🕌 في المسجد'),
              const AndroidNotificationAction('home', '🏠 في البيت'),
              const AndroidNotificationAction('no', 'لسه'),
            ]
          : <AndroidNotificationAction>[];
  return NotificationDetails(
    android: AndroidNotificationDetails(
      'salah_k${kind}_$stamp',
      'تنبيهات الصلاة',
      importance: Importance.max,
      priority: Priority.high,
      category: AndroidNotificationCategory.alarm,
      audioAttributesUsage: AudioAttributesUsage.alarm,
      fullScreenIntent: kind != 0,
      visibility: NotificationVisibility.public,
      sound: sound == null ? null : UriAndroidNotificationSound(Uri.file(sound).toString()),
      actions: actions,
    ),
    iOS: const DarwinNotificationDetails(presentSound: true),
  );
}

Future<void> scheduleAll() async {
  final loc = await Store.loadLoc();
  final log = await Store.getLog();
  final now = DateTime.now();
  final msgs = [for (var k = 0; k < 3; k++) await Store.msg(k)];
  final audios = [for (var k = 0; k < 3; k++) await Store.audio(k)];
  await plugin.cancelAll();

  const offsets = [-10, -5, 5, 20, 0];
  for (var d = 0; d < 3; d++) {
    final day = DateTime(now.year, now.month, now.day + d);
    final dk = dayKey(day);
    final times = timesFor(day, loc.$1, loc.$2);
    for (final p in prayers) {
      final name = prayerNames[p]!;
      final e = log['$dk|$p'] as Map?;
      for (var kind = 0; kind < 5; kind++) {
        final at = times[p]!.add(Duration(minutes: offsets[kind]));
        if (!at.isAfter(now)) continue;
        if (kind == 2 && e?['prayedAt'] != null) continue;
        if (kind == 3 && e?['place'] != null) continue;

        String? customMsg;
        String? customAudio;
        if (kind == 0 || kind == 1) {
          final alertKey = '$dk|$p|$kind';
          final custom = await Store.getCustomAlert(alertKey);
          customMsg = custom['message'];
          customAudio = custom['audio'];
        }

        final titles = [
          customMsg ?? 'قبل $name بـ10 دقايق',
          customMsg ?? 'قبل $name بـ5 دقايق',
          'عدّى 5 دقايق على $name',
          'صليت $name فين؟',
          'حان وقت $name',
        ];
        final body = kind == 3
            ? 'في المسجد ولا في البيت؟'
            : kind == 4
                ? 'حان وقت الصلاة، قوم صلّي'
                : customMsg ?? msgs[kind];

        await plugin.zonedSchedule(
          notifId(dk, p, kind),
          titles[kind],
          body,
          tz.TZDateTime.from(at, tz.UTC),
          _details(kind, kind <= 2 ? (customAudio ?? audios[kind]) : null),
          androidScheduleMode: AndroidScheduleMode.alarmClock,
          payload: '$dk|$p|$kind',
        );
      }
  }
}