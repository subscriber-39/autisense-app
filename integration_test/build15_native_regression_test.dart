import 'build14_native_regression_test.dart' as baseline;
import 'build8_application_ensemble_test.dart' as ensemble;
import 'client_video_playback_test.dart' as video;
import 'personalized_routine_native_test.dart' as routine;
import 'routine_trusted_time_native_test.dart' as trusted;

void main() {
  baseline.main();
  ensemble.main();
  video.main();
  routine.main();
  trusted.main();
}
