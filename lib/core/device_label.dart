/// "Chrome on Windows": how a device is named in the list of devices with
/// order alerts, from its browser's user agent.
library;

String deviceLabelFor(String ua) {
  final browser = ua.contains('Edg/') || ua.contains('EdgA/') || ua.contains('EdgiOS/')
      ? 'Edge'
      : ua.contains('OPR/') || ua.contains('Opera')
      ? 'Opera'
      : ua.contains('SamsungBrowser')
      ? 'Samsung Internet'
      : ua.contains('Firefox/') || ua.contains('FxiOS/')
      ? 'Firefox'
      : ua.contains('Chrome/') || ua.contains('CriOS/')
      ? 'Chrome'
      : ua.contains('Safari/')
      ? 'Safari'
      : 'Browser';
  final os = ua.contains('iPad')
      ? 'iPad'
      : ua.contains('iPhone') || ua.contains('iPod')
      ? 'iPhone'
      : ua.contains('Android')
      ? 'Android'
      : ua.contains('Windows')
      ? 'Windows'
      : ua.contains('CrOS')
      ? 'ChromeOS'
      : ua.contains('Mac OS X') || ua.contains('Macintosh')
      ? 'Mac'
      : ua.contains('Linux')
      ? 'Linux'
      : 'this device';
  return '$browser on $os';
}
