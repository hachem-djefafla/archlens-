#!/usr/bin/env bash
# Builds the archlens demo app: a small Flutter app with three features,
# a shared core barrel and 9 test files, with archlens installed from pub.dev.
#
# Usage: docs/demo/setup.sh <target-folder>
# The folder must not exist. Requires flutter and git on the PATH.
set -euo pipefail

target="${1:?usage: setup.sh <target-folder>}"
if [ -e "$target" ]; then
  echo "error: $target already exists" >&2
  exit 1
fi

flutter create --empty --project-name demo_app "$target" >/dev/null
cd "$target"
rm -rf test

w() { mkdir -p "$(dirname "$1")"; cat > "$1"; }

# ---------------------------------------------------------------- app ----
w lib/main.dart <<'EOF'
import 'package:flutter/material.dart';

import 'app.dart';

void main() => runApp(const App());
EOF

w lib/app.dart <<'EOF'
import 'package:flutter/material.dart';

import 'features/auth/data/auth_repository.dart';
import 'features/auth/presentation/auth_controller.dart';
import 'features/auth/presentation/login_screen.dart';
import 'features/feed/feed_screen.dart';
import 'features/settings/settings_screen.dart';

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Demo'),
            bottom: const TabBar(
              tabs: [Tab(text: 'Login'), Tab(text: 'Feed'), Tab(text: 'Settings')],
            ),
          ),
          body: TabBarView(
            children: [
              LoginScreen(controller: AuthController(AuthRepository())),
              const FeedScreen(),
              const SettingsScreen(),
            ],
          ),
        ),
      ),
    );
  }
}
EOF

# --------------------------------------------------------------- core ----
w lib/core/core.dart <<'EOF'
export 'formatters.dart';
export 'validators.dart';
EOF

w lib/core/formatters.dart <<'EOF'
String greet(String name) => 'Hello, $name';
EOF

w lib/core/validators.dart <<'EOF'
bool isValidPassword(String password) => password.length >= 4;
EOF

# --------------------------------------------------------------- auth ----
w lib/features/auth/data/auth_repository.dart <<'EOF'
import '../../../core/core.dart';

class AuthRepository {
  Future<bool> login(String user, String password) async =>
      user.isNotEmpty && isValidPassword(password);
}
EOF

w lib/features/auth/presentation/auth_controller.dart <<'EOF'
import 'package:flutter/foundation.dart';

import '../data/auth_repository.dart';

class AuthController extends ChangeNotifier {
  AuthController(this.repository);

  final AuthRepository repository;
  bool loggedIn = false;

  Future<void> login(String user, String password) async {
    loggedIn = await repository.login(user, password);
    notifyListeners();
  }
}
EOF

w lib/features/auth/presentation/login_screen.dart <<'EOF'
import 'package:flutter/material.dart';

import 'auth_controller.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key, required this.controller});

  final AuthController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => Center(
        child: controller.loggedIn
            ? const Text('Welcome back')
            : ElevatedButton(
                onPressed: () => controller.login('ada', 'secret'),
                child: const Text('Log in'),
              ),
      ),
    );
  }
}
EOF

# --------------------------------------------------------------- feed ----
w lib/features/feed/feed_service.dart <<'EOF'
import 'package:demo_app/core/core.dart';

class FeedService {
  List<String> items() => [greet('Flutter'), greet('Dart'), greet('archlens')];
}
EOF

w lib/features/feed/feed_screen.dart <<'EOF'
import 'package:flutter/material.dart';

import 'feed_service.dart';

class FeedScreen extends StatelessWidget {
  const FeedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final items = FeedService().items();
    return ListView(children: [for (final i in items) ListTile(title: Text(i))]);
  }
}
EOF

# ----------------------------------------------------------- settings ----
w lib/features/settings/settings_screen.dart <<'EOF'
import 'package:flutter/material.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool dark = false;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      title: const Text('Dark mode'),
      value: dark,
      onChanged: (v) => setState(() => dark = v),
    );
  }
}
EOF

# -------------------------------------------------------------- tests ----
w test/helpers/pump_app.dart <<'EOF'
import 'package:demo_app/app.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> pumpApp(WidgetTester tester) => tester.pumpWidget(const App());
EOF

w test/app_test.dart <<'EOF'
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/pump_app.dart';

void main() {
  testWidgets('shows the three tabs', (tester) async {
    await pumpApp(tester);
    expect(find.byType(Tab), findsNWidgets(3));
  });
}
EOF

w test/core/formatters_test.dart <<'EOF'
import 'package:demo_app/core/formatters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('greet', () => expect(greet('Ada'), 'Hello, Ada'));
}
EOF

w test/core/validators_test.dart <<'EOF'
import 'package:demo_app/core/validators.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('accepts 4+ characters', () => expect(isValidPassword('abcd'), isTrue));
  test('rejects short passwords', () => expect(isValidPassword('abc'), isFalse));
}
EOF

w test/features/auth/auth_repository_test.dart <<'EOF'
import 'package:demo_app/features/auth/data/auth_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final repo = AuthRepository();
  test('logs in with a valid password', () async {
    expect(await repo.login('ada', 'secret'), isTrue);
  });
  test('rejects an empty user', () async {
    expect(await repo.login('', 'secret'), isFalse);
  });
}
EOF

w test/features/auth/auth_controller_test.dart <<'EOF'
import 'package:demo_app/features/auth/data/auth_repository.dart';
import 'package:demo_app/features/auth/presentation/auth_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('login updates loggedIn', () async {
    final controller = AuthController(AuthRepository());
    await controller.login('ada', 'secret');
    expect(controller.loggedIn, isTrue);
  });
}
EOF

w test/features/auth/login_screen_test.dart <<'EOF'
import 'package:demo_app/features/auth/data/auth_repository.dart';
import 'package:demo_app/features/auth/presentation/auth_controller.dart';
import 'package:demo_app/features/auth/presentation/login_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('tapping Log in shows the welcome text', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: LoginScreen(controller: AuthController(AuthRepository()))),
    );
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
  });
}
EOF

w test/features/feed/feed_service_test.dart <<'EOF'
import 'package:demo_app/features/feed/feed_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('three greeted items', () => expect(FeedService().items(), hasLength(3)));
}
EOF

w test/features/feed/feed_screen_test.dart <<'EOF'
import 'package:demo_app/features/feed/feed_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('lists the feed items', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: FeedScreen())));
    expect(find.text('Hello, archlens'), findsOneWidget);
  });
}
EOF

w test/features/settings/settings_screen_test.dart <<'EOF'
import 'package:demo_app/features/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows the dark mode switch', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SettingsScreen())));
    expect(find.text('Dark mode'), findsOneWidget);
  });
}
EOF

# ---------------------------------------------------- archlens + git ----
flutter pub add --dev archlens >/dev/null
printf '.archlens/\n.demo_env\narchlens-demo.*\n' >> .gitignore

git init -q -b main
git config user.name "archlens demo"
git config user.email "demo@example.com"
git config commit.gpgsign false
git config core.autocrlf false
git add -A
git commit -q -m "Demo app"
git checkout -q -b feature

# Warm up: the first `dart run archlens` compiles the executable, and the
# first `flutter test` compiles the test runner. Do both now, not on camera.
dart run archlens --version >/dev/null
flutter test >/dev/null

echo "Demo app ready in $target (branch: feature, base: main)"
