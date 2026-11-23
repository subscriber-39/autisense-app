// Compatibility entrypoint. The source table, not the display rubric, is the
// exhaustive ensemble oracle. Previous invalid-export failure evidence remains
// in docs/verification/build8-ensemble-runtime.json.
import 'build8_rebuilt_parity_test.dart' as gate;

void main() => gate.main();
