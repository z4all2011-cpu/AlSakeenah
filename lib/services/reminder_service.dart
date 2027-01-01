import 'dart:io';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import '../models/prayer_settings.dart';
import '../models/reminder_settings.dart';

enum WidgetPinResult {
  requested,
  unsupported,
}

/// جسر التواصل مع نظام التذكيرات الأصلية وويدجت الشاشة الرئيسية في أندرويد (Kotlin).
class ReminderService {
  ReminderService._();

  static const MethodChannel _channel =
      MethodChannel('com.alsakeenah.al_sakeenah/reminders');

  static void Function(String target)? _onTapListener;
  static bool _handlerRegistered = false;

  static void setOnReminderTapListener(void Function(String target)? listener) {
    _onTapListener = listener;
    if (!_handlerRegistered) {
      _handlerRegistered = true;
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'onReminderTapped' && call.arguments is String) {
          _onTapListener?.call(call.arguments as String);
        }
      });
    }
  }

  /// يطلب صلاحية الإشعارات على أندرويد 13+ فقط عند حاجة المستخدم الفعلية لها.
  static Future<bool> ensureNotificationPermission() async {
    if (!Platform.isAndroid) return true;
    try {
      final status = await Permission.notification.status;
      if (status.isGranted) return true;
      final requested = await Permission.notification.request();
      return requested.isGranted;
    } catch (_) {
      return true;
    }
  }

  static Future<void> setSoundMode(bool useSound) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('setSoundMode', {
        'useSound': useSound,
      });
    } catch (_) {}
  }

  static Future<void> scheduleReminder(ReminderItemConfig item) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('scheduleReminder', {
        'id': item.id,
        'enabled': item.enabled,
        'hour': item.hour,
        'minute': item.minute,
      });
    } catch (_) {}
  }

  static Future<void> schedulePrayerAlarm({
    required String prayerId,
    required bool enabled,
    required int hour,
    required int minute,
    required bool useSound,
  }) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('schedulePrayerAlarm', {
        'prayerId': prayerId,
        'enabled': enabled,
        'hour': hour,
        'minute': minute,
        'useSound': useSound,
      });
    } catch (_) {}
  }

  /// يُزامن الإشعار الثابت الاختياري للعدّ التنازلي للصلاة القادمة والتاريخ الهجري في أندرويد.
  static Future<void> syncOngoingPrayerNotification(
    PrayerSettings settings,
  ) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('syncOngoingPrayerNotification', {
        'enabled': settings.ongoingPrayerNotificationEnabled,
        'cityName': settings.city.arabicName,
        'latitude': settings.city.latitude,
        'longitude': settings.city.longitude,
        'utcOffsetHours': settings.city.utcOffsetHours,
        'method': settings.method.name,
        'madhab': settings.madhab.name,
        'hijriDayOffset': settings.hijriDayOffset,
      });
    } catch (_) {}
  }

  static Future<void> sendTestNotification({required bool useSound}) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('testNotification', {
        'useSound': useSound,
      });
    } catch (_) {}
  }

  static Future<String?> consumeInitialTarget() async {
    if (!Platform.isAndroid) return null;
    try {
      return await _channel.invokeMethod<String>('consumeInitialTarget');
    } catch (_) {
      return null;
    }
  }

  static Future<WidgetPinResult> requestPinWidget() async {
    if (!Platform.isAndroid) return WidgetPinResult.unsupported;
    try {
      final res = await _channel.invokeMethod<String>('requestPinWidget');
      return res == 'requested'
          ? WidgetPinResult.requested
          : WidgetPinResult.unsupported;
    } catch (_) {
      return WidgetPinResult.unsupported;
    }
  }
}
