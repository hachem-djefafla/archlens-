import 'storage_stub.dart'
    if (dart.library.io) 'storage_io.dart'
    if (dart.library.js_interop) 'storage_web.dart';

abstract class Storage {
  factory Storage() => createStorage();
}
