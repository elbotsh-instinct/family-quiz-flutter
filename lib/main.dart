import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'app/app_scope.dart';
import 'app/bootstrap.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final AppState state = await AppBootstrap.run();
  runApp(FamilyQuizApp(state: state));
}
