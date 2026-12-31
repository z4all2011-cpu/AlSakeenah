import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../config/app_config.dart';

/// خدمة مشاركة النصوص وتطبيق "السكينة" عبر نافذة المشاركة الأصلية في أندرويد (ACTION_SEND)
/// بدون إضافة اعتماديات ثقيلة، مع بديل آمن لنسخ الرسالة للحافظة عند عدم توفر القناة.
class ShareService {
  ShareService._();

  static const MethodChannel _channel =
      MethodChannel('com.alsakeenah.al_sakeenah/share');

  static Future<void> shareText(
    BuildContext context, {
    required String text,
    String? subject,
    String? chooserTitle,
    String fallbackCopiedMessage = 'تم النسخ إلى الحافظة',
  }) async {
    try {
      await _channel.invokeMethod<bool>('shareText', {
        'text': text,
        'subject': subject ?? AppConfig.appFullTitle,
        'chooserTitle': chooserTitle ?? 'مشاركة من تطبيق السكينة',
      });
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: text));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(fallbackCopiedMessage)),
        );
      }
    }
  }

  static Future<void> shareApp(BuildContext context) {
    return shareText(
      context,
      text: AppConfig.shareAppMessage,
      subject: AppConfig.appFullTitle,
      chooserTitle: 'مشاركة تطبيق السكينة (صدقة جارية)',
      fallbackCopiedMessage: 'تم نسخ رسالة ورابط مشاركة التطبيق إلى الحافظة',
    );
  }

  static Future<bool> shareImage(
    BuildContext context, {
    required Uint8List bytes,
    required String fileName,
    String? caption,
    String chooserTitle = 'مشاركة بطاقة الآية',
  }) async {
    try {
      final shared = await _channel.invokeMethod<bool>('shareImage', {
        'bytes': bytes,
        'fileName': fileName,
        'caption': caption,
        'chooserTitle': chooserTitle,
      });
      return shared ?? true;
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تعذّر فتح نافذة مشاركة الصورة على هذا الجهاز'),
          ),
        );
      }
      return false;
    }
  }
}
