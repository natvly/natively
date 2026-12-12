import 'package:nitro_http/nitro_http.dart';

import '../domain/user.dart';
import '../domain/user_repository.dart';
import 'random_day.dart';

final _client = NitroHttpClient(
  settings: const ClientSettings(
    baseUrl: 'https://randomuser.me',
    timeout: Duration(seconds: 20),
  ),
);

final UserRepository userRepository = NitroUserRepository(_client);

class NitroUserRepository implements UserRepository {
  const NitroUserRepository(this._client);

  final NitroHttpClient _client;

  @override
  Future<List<User>> fetchUsers({int count = 20}) async {
    if (count < 1 || count > 5000) {
      throw RangeError.range(count, 1, 5000, 'count');
    }

    try {
      final response = await _client.get(
        '/api/1.4/',
        query: {
          'results': '$count',
          'inc': 'name,picture,phone',
        },
      );

      if (!response.isSuccess) {
        throw UserFetchException(
          'Unable to load users (HTTP ${response.statusCode}).',
        );
      }

      final json = response.bodyToJson();

      if (json case {'results': final List<dynamic> results}) {
        return results.map(_parseUser).toList(growable: false);
      }

      throw const UserFetchException(
        'The server returned an unexpected response.',
      );
    } on NitroHttpTimeoutException catch (error) {
      throw UserFetchException(
        'The request timed out. Please try again.',
        cause: error,
      );
    } on NitroHttpException catch (error) {
      throw UserFetchException(
        'Could not load users. Please try again.',
        cause: error,
      );
    }
  }

  User _parseUser(Object? json) {
    if (json case {
      'name': {'first': final String firstName, 'last': final String lastName},
      'picture': {'large': final String avatar},
      'phone': final String phoneNumber,
    }) {
      return User(
        fullName: '$firstName $lastName',
        imageAvatar: Uri.parse(avatar),
        phoneNumber: phoneNumber,
        lastMessagedOn: randomDay(),
      );
    }

    throw const UserFetchException('The server returned invalid user data.');
  }
}
