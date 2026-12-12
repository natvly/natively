import 'user.dart';

abstract interface class UserRepository {
  Future<List<User>> fetchUsers({int count = 20});
}

class UserFetchException implements Exception {
  const UserFetchException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => message;
}
