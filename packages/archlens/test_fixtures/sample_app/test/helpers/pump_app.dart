import 'package:flutter_test/flutter_test.dart';
import 'package:sample_app/app.dart';

Future<void> pumpApp(WidgetTester tester) => tester.pumpWidget(const App());
