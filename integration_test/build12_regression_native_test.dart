import 'build8_application_ensemble_test.dart' as ensemble;
import 'client_activity_ui_test.dart' as video;
import 'referral_native_failure_test.dart' as maps;
import 'parent_planner_native_test.dart' as legacy;

// All native regressions share one installation; no live Firebase writes.
void main() {
  ensemble.main();
  video.main();
  maps.main();
  legacy.main();
}
