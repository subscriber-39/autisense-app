import 'client_activity_ui_test.dart' as participation;
import 'daily_exercises_offline_test.dart' as daily;

// One native runner avoids repeated VM attachment between APK installations.
void main() {
  participation.main();
  daily.main();
}
