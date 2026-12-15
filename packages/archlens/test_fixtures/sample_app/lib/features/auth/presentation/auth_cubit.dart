import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:sample_app/features/auth/data/auth_repository.dart';

class AuthCubit extends Cubit<int> {
  AuthCubit(this.repo) : super(0);
  final AuthRepository repo;
}
