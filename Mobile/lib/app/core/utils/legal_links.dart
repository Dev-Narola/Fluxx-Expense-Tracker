import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

/// The privacy policy and terms are pages on the Flux server; .env can point elsewhere.
Future<void> openLegalPage({required bool privacy}) async {
  final key = privacy ? 'PRIVACY_POLICY_URL' : 'TERMS_URL';
  final configured = dotenv.env[key] ?? '';
  final base = (dotenv.env['API_BASE_URL'] ?? '').replaceAll(RegExp(r'/+$'), '');
  final url = configured.isNotEmpty ? configured : '$base/${privacy ? 'privacy' : 'terms'}';
  // In-app browser view: the page opens inside Flux and Back returns to it.
  final opened = url.startsWith('http') &&
      await launchUrl(Uri.parse(url), mode: LaunchMode.inAppBrowserView);
  if (!opened) Get.snackbar('Unavailable', 'This page could not be opened right now.');
}
