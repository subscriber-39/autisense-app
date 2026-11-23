import 'authoritative_model_vectors_test.dart' as model_vectors;
import 'build7_edit_child_native_test.dart' as edit_child;
import 'client_activity_responsive_test.dart' as activity_layout;
import 'domain_model_compatibility_test.dart' as model_contract;
import 'referral_native_failure_test.dart' as referral;
import 'result_report_refinement_native_test.dart' as report;

// One packaged Android runner covers the unchanged native contracts and the
// Build 14 activity/referral/report surfaces without touching real records.
void main() {
  model_vectors.main();
  model_contract.main();
  activity_layout.main();
  referral.main();
  edit_child.main();
  report.main();
}
