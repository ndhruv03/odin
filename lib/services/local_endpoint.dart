class LocalEndpoint {
  LocalEndpoint._();

  static const String ollamaOnDeviceUrl = 'http://127.0.0.1:11434/v1';
  static const String lmStudioOnDeviceUrl = 'http://127.0.0.1:1234/v1';
  static const String ollamaEmulatorUrl = 'http://10.0.2.2:11434/v1';
  static const String lmStudioEmulatorUrl = 'http://10.0.2.2:1234/v1';

  static Uri? parse(String baseUrl) {
    final trimmed = baseUrl.trim();
    if (trimmed.isEmpty) return null;
    return Uri.tryParse(trimmed);
  }

  static bool isLocalHost(String baseUrl) {
    final uri = parse(baseUrl);
    if (uri == null || uri.host.isEmpty) return false;
    return isLocalHostname(uri.host);
  }

  static bool isLocalHostname(String host) {
    final normalized = host.trim().toLowerCase();
    if (normalized == 'localhost' ||
        normalized == '127.0.0.1' ||
        normalized == '::1' ||
        normalized == '10.0.2.2') {
      return true;
    }

    final parts = normalized.split('.');
    if (parts.length != 4) return false;
    final octets = parts.map(int.tryParse).toList();
    if (octets.any((value) => value == null || value < 0 || value > 255)) {
      return false;
    }

    final a = octets[0]!;
    final b = octets[1]!;
    if (a == 10) return true;
    if (a == 192 && b == 168) return true;
    if (a == 172 && b >= 16 && b <= 31) return true;
    return false;
  }

  static bool isAllowedBaseUrl(String baseUrl) {
    final uri = parse(baseUrl);
    if (uri == null || uri.host.isEmpty) return false;
    if (uri.scheme == 'https') return true;
    return uri.scheme == 'http' && isLocalHostname(uri.host);
  }

  static bool requiresApiKey(String baseUrl) => !isLocalHost(baseUrl);

  static String lanUrl({
    required String host,
    int port = 11434,
    String path = '/v1',
  }) {
    final cleanedHost = host.trim();
    return 'http://$cleanedHost:$port$path';
  }
}
