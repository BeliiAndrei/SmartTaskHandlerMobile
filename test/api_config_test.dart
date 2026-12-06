import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_task_handler_mobile/data/api_config.dart';

/// `apiBaseUrl` and `apiTimeout` are read from `--dart-define`, so which branch
/// runs depends on how the test itself was started. Both are covered:
///
///   flutter test test/api_config_test.dart
///   flutter test test/api_config_test.dart \
///     --dart-define=API_BASE_URL=https://example.azurewebsites.net/ \
///     --dart-define=API_TIMEOUT_SECONDS=30
void main() {
  group('without --dart-define (local backend)', () {
    test('falls back to the host address for the platform', () {
      if (usesRemoteBackend) return; // configured run, covered below
      expect(
        apiBaseUrl,
        defaultTargetPlatform == TargetPlatform.android && !kIsWeb
            ? 'http://10.0.2.2:8080'
            : 'http://localhost:8080',
      );
    });

    test('keeps the short timeout', () {
      if (usesRemoteBackend || configuredApiTimeoutSeconds > 0) return;
      expect(apiTimeout, const Duration(seconds: 8));
    });
  });

  group('with --dart-define (deployed backend)', () {
    test('uses the configured address and drops a trailing slash', () {
      if (!usesRemoteBackend) return;
      expect(apiBaseUrl, isNot(endsWith('/')));
      expect(apiBaseUrl, configuredApiBaseUrl.replaceFirst(RegExp(r'/$'), ''));
    });

    test('an explicit API_TIMEOUT_SECONDS wins', () {
      if (configuredApiTimeoutSeconds <= 0) return;
      expect(apiTimeout, Duration(seconds: configuredApiTimeoutSeconds));
    });

    test('a remote backend without an explicit timeout gets 45 s', () {
      if (!usesRemoteBackend || configuredApiTimeoutSeconds > 0) return;
      // Long enough to outlast the cold start of an idle free-tier service.
      expect(apiTimeout, const Duration(seconds: 45));
    });
  });
}
