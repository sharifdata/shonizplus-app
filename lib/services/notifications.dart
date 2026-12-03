import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../core/api.dart';
import '../core/config.dart';
import '../core/format.dart';
import '../core/storage.dart';
import '../data/models.dart';
import '../data/stores.dart';

class InboxItem {
  InboxItem(this.title, this.body, this.time, {this.payload});

  final String title;
  final String body;
  final DateTime time;
  final String? payload;

  Map<String, dynamic> toJson() =>
      {'title': title, 'body': body, 'time': time.millisecondsSinceEpoch, 'payload': payload};

  static InboxItem fromJson(Map<String, dynamic> j) => InboxItem(
        asStr(j['title']),
        asStr(j['body']),
        DateTime.fromMillisecondsSinceEpoch(asInt(j['time'])),
        payload: j['payload']?.toString(),
      );
}

/// Local notifications + in-app inbox.
///
/// Order status changes are detected by the app itself (no backend change):
/// when the app starts, resumes or every few minutes while open, orders are
/// compared with the last known statuses and a notification is shown.
///
/// Marketing / broadcast push needs a push provider (Pushe, Najva or Firebase):
/// see README "Push notifications".
class Notifications {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static const _channelId = 'orders';
  static const _channelName = 'وضعیت سفارش‌ها';

  static final inbox = ValueNotifier<List<InboxItem>>([]);
  static final tapped = ValueNotifier<String?>(null);
  static int _nextId = 1;

  static Future<void> init() async {
    const android = AndroidInitializationSettings('ic_stat_notify');
    await _plugin.initialize(
      const InitializationSettings(android: android),
      onDidReceiveNotificationResponse: (r) => tapped.value = r.payload ?? 'inbox',
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp == true) {
      tapped.value = launch?.notificationResponse?.payload ?? 'inbox';
    }
    await _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(const AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: 'اطلاع از تغییر وضعیت سفارش‌ها و پیشنهادهای ویژه',
          importance: Importance.high,
        ));
    final saved = await LocalStore.get('inbox');
    if (saved is List) {
      inbox.value = asMapList(saved).map(InboxItem.fromJson).toList();
    }
  }

  static Future<void> requestPermission() async {
    if (Prefs.flag('asked_notification_permission')) return;
    await Prefs.setFlag('asked_notification_permission', true);
    await _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  }

  static Future<void> show(String title, String body, {String? payload}) async {
    await _plugin.show(
      _nextId++,
      title,
      body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          importance: Importance.high,
          priority: Priority.high,
          color: Brand.red,
          styleInformation: BigTextStyleInformation(body),
        ),
      ),
      payload: payload,
    );
    final items = [InboxItem(title, body, DateTime.now(), payload: payload), ...inbox.value];
    inbox.value = items.take(50).toList();
    await LocalStore.put('inbox', inbox.value.map((e) => e.toJson()).toList());
    await Prefs.setInt('inbox_unread', Prefs.integer('inbox_unread') + 1);
  }

  static int get unread => Prefs.integer('inbox_unread');
  static Future<void> markRead() => Prefs.setInt('inbox_unread', 0);

  static bool _checking = false;

  /// Compares the user's orders with the last known statuses.
  static Future<void> checkOrders() async {
    if (_checking || !auth.loggedIn) return;
    _checking = true;
    try {
      final data = asMap(await Api.I.get('orders/', query: {'page_size': 30, 'ordering': '-created_at'}));
      final orders = asMapList(data['results']).map(Order.new).toList();
      await LocalStore.put('user:orders', asMapList(data['results']));
      final known = asMap(await LocalStore.get('user:order_status'));
      final firstRun = known.isEmpty;
      final next = <String, dynamic>{};
      for (final o in orders) {
        final state = '${o.status}|${o.isPaid}';
        next['${o.id}'] = state;
        final before = known['${o.id}'];
        if (!firstRun && before != null && before != state) {
          await show(
            'سفارش ${fa(o.displayCode)}',
            'وضعیت سفارش شما: ${o.statusLabel}',
            payload: 'order:${o.id}',
          );
        }
      }
      await LocalStore.put('user:order_status', next);
    } catch (_) {
      // offline or logged out: try again later
    } finally {
      _checking = false;
    }
  }
}
