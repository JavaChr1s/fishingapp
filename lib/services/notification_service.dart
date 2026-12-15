import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../data/species_catalog.dart';
import '../models/license_document.dart';
import '../models/regulation.dart';

class PlannedReminder {
  const PlannedReminder(this.id, this.when, this.title, this.body);
  final int id;
  final DateTime when;
  final String title;
  final String body;
}

/// Plant lokale Erinnerungen: Ablauf von Dokumenten sowie Beginn und Ende von
/// Schonzeiten der Lieblingsarten. Es wird nichts an einen Server gesendet.
class ReminderPlanner {
  const ReminderPlanner();

  List<PlannedReminder> plan({
    required DateTime now,
    required List<LicenseDocument> documents,
    StateRegulation? regulation,
    List<String> favoriteSpecies = const [],
    int horizonDays = 120,
  }) {
    final out = <PlannedReminder>[];
    final horizon = now.add(Duration(days: horizonDays));
    var id = 1000;

    for (final d in documents) {
      final until = d.validUntil;
      if (until == null) continue;
      final remind = DateTime(until.year, until.month, until.day, 9).subtract(Duration(days: d.remindDaysBefore));
      if (remind.isAfter(now) && remind.isBefore(horizon)) {
        out.add(PlannedReminder(id++, remind, '${d.type.label} läuft bald ab',
            '„${d.title}“ ist nur noch bis ${_fmt(until)} gültig. Rechtzeitig verlängern!'));
      }
    }

    if (regulation != null) {
      for (final sid in favoriteSpecies) {
        final name = findSpecies(sid)?.name ?? sid;
        for (final rule in regulation.rulesFor(sid)) {
          if (rule.isConditional) continue;
          for (final season in rule.closedSeasons) {
            final start = season.nextStart(now);
            final before = DateTime(start.year, start.month, start.day, 18).subtract(const Duration(days: 1));
            if (before.isAfter(now) && before.isBefore(horizon)) {
              out.add(PlannedReminder(id++, before, 'Morgen beginnt die $name-Schonzeit',
                  'In ${regulation.state.label} ist $name ab ${_fmt(start)} geschont (bis ${season.to.format()}).'));
            }
            var end = season.to.inYear(now.year);
            if (!end.isAfter(now)) end = season.to.inYear(now.year + 1);
            final open = DateTime(end.year, end.month, end.day, 7).add(const Duration(days: 1));
            if (open.isAfter(now) && open.isBefore(horizon)) {
              out.add(PlannedReminder(id++, open, '$name ist wieder offen! 🎣',
                  'Die Schonzeit in ${regulation.state.label} ist vorbei. Petri Heil!'));
            }
          }
        }
      }
    }
    out.sort((a, b) => a.when.compareTo(b.when));
    // iOS erlaubt max. 64 geplante Benachrichtigungen.
    return out.take(60).toList();
  }

  static String _fmt(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
}

class NotificationService {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  bool get supported => !kIsWeb && (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android);

  Future<void> init() async {
    if (!supported || _ready) return;
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Europe/Berlin'));
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    _ready = true;
  }

  Future<bool> requestPermission() async {
    if (!supported) return false;
    await init();
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) return await ios.requestPermissions(alert: true, badge: true, sound: true) ?? false;
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) return await android.requestNotificationsPermission() ?? false;
    return false;
  }

  Future<void> reschedule(List<PlannedReminder> reminders) async {
    if (!supported) return;
    await init();
    await _plugin.cancelAll();
    const details = NotificationDetails(
      android: AndroidNotificationDetails('reminders', 'Erinnerungen',
          channelDescription: 'Schonzeiten und Ablauf von Dokumenten', importance: Importance.defaultImportance),
      iOS: DarwinNotificationDetails(),
    );
    for (final r in reminders) {
      await _plugin.zonedSchedule(
        id: r.id,
        scheduledDate: tz.TZDateTime.from(r.when, tz.local),
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: r.title,
        body: r.body,
      );
    }
  }
}
