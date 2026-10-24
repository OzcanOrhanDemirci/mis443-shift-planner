import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/pb_gateway.dart';
import '../../data/repositories.dart';

/// Login / register. Registration is PocketBase open email signup
/// (role manager, empty business); "start with sample data" is offered on
/// first business creation (plan §12).
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _register = false;
  String? _error;

  Future<void> _submit() async {
    setState(() => _error = null);
    final pb = PbGateway();
    try {
      final session = _register
          ? await pb.register(_email.text.trim(), _password.text)
          : await pb.login(_email.text.trim(), _password.text);
      ref.read(sessionProvider.notifier).set(session);
    } on ServerUnavailableException catch (e) {
      setState(() => _error = e.toString());
    }
  }

  void _demoMode() {
    // Serverless tour: a manager session over the built-in sample data
    // (real PocketBase login is required for live data).
    ref.read(sessionProvider.notifier).set(Session('demo', 'manager', null));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SizedBox(
          width: 380,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(_register ? 'Hesap oluştur' : 'Vardiya',
                      style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 4),
                  Text('E-posta ile giriş', style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _email,
                    decoration: const InputDecoration(labelText: 'E-posta'),
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _password,
                    decoration: const InputDecoration(labelText: 'Parola'),
                    obscureText: true,
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(onPressed: _submit, child: Text(_register ? 'Kayıt ol' : 'Giriş yap')),
                  TextButton(
                    onPressed: () => setState(() => _register = !_register),
                    child: Text(_register ? 'Hesabım var, giriş yapayım' : 'Hesabım yok, kayıt ol'),
                  ),
                  const Divider(),
                  OutlinedButton.icon(
                    onPressed: _demoMode,
                    icon: const Icon(Icons.play_arrow_outlined),
                    label: const Text('Demo modunda gez (sunucusuz, örnek veri)'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
