// Runs the widget tests of the chapters in the real app:
//
//   flutter test integration_test -d macos
import 'package:integration_test/integration_test.dart';

import '../test/chapters_test.dart' as chapters;
import '../test/ui_gallery_test.dart' as gallery;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  chapters.main();
  gallery.main();
}
