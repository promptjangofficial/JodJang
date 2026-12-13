import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/widgets.dart';

import 'app.dart';
import 'data/database.dart';
import 'features/repeats/reminders.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  startApp(
    AppDatabase(driftDatabase(name: 'jodjang')),
    reminders: const AndroidReminders(),
  );
}
