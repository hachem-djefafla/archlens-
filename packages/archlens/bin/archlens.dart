import 'dart:io';

import 'package:archlens/archlens.dart';

Future<void> main(List<String> args) async {
  exitCode = await ArchlensCommandRunner().run(args);
}
