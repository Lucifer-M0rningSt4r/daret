import 'package:url_launcher/url_launcher.dart';

/// Opens WhatsApp with a pre-filled message for user review and manual sending.
/// Never sends automated messages without explicit user action.
abstract final class WhatsAppService {
  static Future<bool> openChatWithMessage({
    String? phoneNumber,
    required String message,
  }) async {
    final encoded = Uri.encodeComponent(message);
    final cleanedPhone = phoneNumber?.replaceAll(RegExp(r'[^0-9+]'), '');

    final Uri uri;
    if (cleanedPhone != null && cleanedPhone.isNotEmpty) {
      final normalized = cleanedPhone.startsWith('0')
          ? '212${cleanedPhone.substring(1)}'
          : cleanedPhone.replaceAll('+', '');
      uri = Uri.parse('https://wa.me/$normalized?text=$encoded');
    } else {
      uri = Uri.parse('https://wa.me/?text=$encoded');
    }

    if (await canLaunchUrl(uri)) {
      return launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    return false;
  }
}
