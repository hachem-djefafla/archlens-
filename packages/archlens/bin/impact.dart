import 'dart:io';

import 'package:archlens/archlens.dart';

/// `dart run archlens:impact ...` is shorthand for `archlens impact ...`.
Future<void> main(List<String> args) async {
  exitCode = await ArchlensCommandRunner().run(['impact', ...args]);
}
