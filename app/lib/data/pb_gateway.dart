import 'package:pocketbase/pocketbase.dart';

import 'repositories.dart';
import '../core/config.dart';

/// PocketBase gateway: email+password auth only (no OAuth2, plan §11).
class PbGateway {
  final PocketBase pb = PocketBase(AppConfig.pbUrl);

  Future<Session> login(String email, String password) async {
    try {
      final auth = await pb.collection('users').authWithPassword(email, password);
      return _session(auth);
    } catch (_) {
      throw ServerUnavailableException('giriş başarısız');
    }
  }

  Future<Session> register(String email, String password) async {
    try {
      await pb.collection('users').create(body: {
        'email': email,
        'password': password,
        'passwordConfirm': password,
        'role': 'manager',
      });
      return login(email, password);
    } catch (_) {
      throw ServerUnavailableException('kayıt yapılamadı');
    }
  }

  Session _session(RecordAuth auth) {
    final record = auth.record;
    return Session(
      auth.token,
      record.data['role']?.toString() ?? 'employee',
      record.data['business']?.toString(),
    );
  }
}

