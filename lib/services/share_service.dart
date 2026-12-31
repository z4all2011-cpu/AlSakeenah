import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../config/app_config.dart';

/// خدمة مشاركة تطبيق "السكينة" عبر نافذة المشاركة الأصلية في أندرويد (ACTION_SEND)
/// بدون إضافة اعتماديات ثقيلة، مع بديل آمن لنسخ الرسالة للحافظة عند عدم توفر القناة.
class ShareService {
  ShareService._();

  static const MethodChannel _channel =
      MethodChannel('com.alsakeenah.al_sakeenah/share');

  static Future<void> shareApp(BuildContext context) async {
    final text = AppConfig.shareAppMessage;
    try {
      await _channel.invokeMethod<bool>('shareText', {
        'text': text,
        'subject': AppConfig.appFullTitle,
        'chooserTitle': 'مشاركة تطبيق السكينة (صدقة جارية)',
      });
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: text));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم نسخ رسالة ورابط مشاركة التطبيق إلى الحافظة'),
          ),
        );
      }
    }
  }
}
