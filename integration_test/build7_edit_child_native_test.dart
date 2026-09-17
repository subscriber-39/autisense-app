import 'package:integration_test/integration_test.dart';

import '../test/build7_edit_child_test.dart' show registerNativeEditChildTest;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  registerNativeEditChildTest();
}
