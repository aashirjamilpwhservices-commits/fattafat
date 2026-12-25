import 'package:url_launcher/url_launcher.dart';
import 'package:web/web.dart' as web;

import 'formatters.dart';

Future<void> openUrl(String url) async {
  await launchUrl(Uri.parse(url), webOnlyWindowName: url.startsWith('tel:') ? '_self' : '_blank');
}

Future<void> callNumber(String phone) => openUrl('tel:${internationalPhone(phone)}');

Future<void> whatsappNumber(String phone, [String? text]) =>
    openUrl('https://wa.me/${waPhone(phone)}${text == null ? '' : '?text=${Uri.encodeComponent(text)}'}');

Future<void> whatsappShare(String text) => openUrl('https://wa.me/?text=${Uri.encodeComponent(text)}');

String mapLink(double lat, double lng) => 'https://www.google.com/maps?q=$lat,$lng';

/// The site's own origin, for tracking links.
String get siteOrigin => web.window.location.origin;

String trackingLink(String token) => '$siteOrigin/track/$token';

/// The rider's private link for one order (v2.0 section 7).
String riderJobLink(String token) => '$siteOrigin/rider-job/$token';
