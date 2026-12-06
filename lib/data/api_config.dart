import 'package:flutter/foundation.dart';

/// Where the backend lives and how long to wait for it.
///
/// Both values come from `--dart-define`, so one build of the app can talk to a
/// local `dotnet run` or to a cloud deployment without touching the code:
///
/// ```
/// flutter run --dart-define=API_BASE_URL=https://my-api.azurewebsites.net
/// ```

/// Empty unless `--dart-define=API_BASE_URL=...` was passed at build time.
const configuredApiBaseUrl = String.fromEnvironment('API_BASE_URL');

/// 0 unless `--dart-define=API_TIMEOUT_SECONDS=...` was passed at build time.
const configuredApiTimeoutSeconds = int.fromEnvironment('API_TIMEOUT_SECONDS');

/// True when the app was built against an explicit backend address, i.e. a
/// deployed one rather than a backend running on this very machine.
bool get usesRemoteBackend => configuredApiBaseUrl.isNotEmpty;

String get apiBaseUrl {
  if (usesRemoteBackend) {
    return configuredApiBaseUrl.replaceFirst(RegExp(r'/$'), '');
  }
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    // Android's 10.0.2.2 alias routes from the emulator to the host machine.
    return 'http://10.0.2.2:8080';
  }
  return 'http://localhost:8080';
}

/// How long a single request may take.
///
/// A backend on localhost answers in milliseconds, so 8 s keeps a dead server
/// from freezing the UI. A deployed one is a different story: over mobile data,
/// and especially on a free hosting tier that unloads an idle app, the *first*
/// request has to wait for the whole service to start - routinely 15-40 s. With
/// the local 8 s budget that first login would always fail, so a remote backend
/// gets a much longer default. Override either with
/// `--dart-define=API_TIMEOUT_SECONDS=<n>`.
Duration get apiTimeout => Duration(
  seconds: configuredApiTimeoutSeconds > 0
      ? configuredApiTimeoutSeconds
      : (usesRemoteBackend ? 45 : 8),
);
