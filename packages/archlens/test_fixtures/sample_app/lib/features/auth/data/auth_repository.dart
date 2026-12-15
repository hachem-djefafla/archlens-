import '../../../core/core.dart';
import '../domain/user.dart';

class AuthRepository {
  AuthRepository(this.storage);
  final Storage storage;
  Future<User> login() async => User('a');
}
