import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'app_test.dart' as app_test;
import 'auth_flow_test.dart' as auth_flow_test;
import 'google_sign_in_test.dart' as google_sign_in_test;

// Single entrypoint used by CI smoke jobs so Flutter performs one native
// build and device install/launch instead of one per *_test.dart file.
// Named without the `_test.dart` suffix so `flutter test integration_test/`
// does not double-run the suites.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('app_test', app_test.main);
  group('google_sign_in_test', google_sign_in_test.main);
  group('auth_flow_test', auth_flow_test.main);
}
