import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design.dart';
import '../../data/pb_gateway.dart';
import '../../data/repositories.dart';

/// Split-screen login: animated brand hero (waves + sunset) on wide
/// screens, glass form card; demo button enters the serverless tour.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _register = false;
  bool _obscure = true;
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
      setState(() => _error = e.message);
    }
  }

  void _demoMode() {
    ref.read(sessionProvider.notifier).set(Session('demo', 'manager', null));
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 980;
    return Scaffold(
      body: wide
          ? Row(
              children: [
                Expanded(flex: 5, child: _Hero(wide: true)),
                Expanded(flex: 4, child: Center(child: _form(context, maxWidth: 420))),
              ],
            )
          : Stack(
              children: [
                const Positioned.fill(child: _Hero(wide: false)),
                SafeArea(
                  child: Center(
                    child: SingleChildScrollView(
                      child: _form(context, maxWidth: 420, overlay: true),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _form(BuildContext context, {required double maxWidth, bool overlay = false}) {
    return GlassCard(
      margin: const EdgeInsets.all(24),
      padding: const EdgeInsets.all(26),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!overlay) ...[
              const VardiyaMark(size: 44),
              const SizedBox(height: 22),
            ] else ...[
              const Center(child: VardiyaMark(size: 40)),
              const SizedBox(height: 18),
            ],
            Text(
              _register ? 'Hesap oluştur' : 'Tekrar hoş geldin',
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              _register
                  ? 'İşletmeni oluştur, ekibini davet et.'
                  : 'Kıyı kulübünün haftasını yönet.',
              style: const TextStyle(fontSize: 12.5),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                hintText: 'e-posta',
                prefixIcon: Icon(Icons.mail_outline_rounded, size: 17),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _password,
              obscureText: _obscure,
              decoration: InputDecoration(
                hintText: 'parola',
                prefixIcon: const Icon(Icons.lock_outline_rounded, size: 17),
                suffixIcon: IconButton(
                  icon: Icon(_obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 17),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
              onSubmitted: (_) => _submit(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: V.rose.withValues(alpha: .10),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: V.rose.withValues(alpha: .4)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, size: 15, color: V.rose),
                    const SizedBox(width: 8),
                    Expanded(
                        child: Text(_error!,
                            style: const TextStyle(fontSize: 11.5, color: V.rose))),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 18),
            FilledButton(
              onPressed: _submit,
              child: Text(_register ? 'Hesabı oluştur' : 'Giriş yap'),
            ),
            TextButton(
              onPressed: () => setState(() => _register = !_register),
              child: Text(_register ? 'Hesabım var, giriş yapayım' : 'Hesabım yok, kayıt ol'),
            ),
            const Divider(height: 26),
            OutlinedButton.icon(
              onPressed: _demoMode,
              icon: const Icon(Icons.play_arrow_rounded, size: 18, color: V.teal),
              label: const Text('Demo modunda gez · sunucusuz'),
            ),
            const SizedBox(height: 8),
            Text(
              'Demo, örnek 25 kişilik senaryoyla çalışır; canlı veri kurulumdan sonra.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 10.5,
                  color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .5)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Animated seaside hero: layered waves, sun, gulls.
class _Hero extends StatefulWidget {
  final bool wide;
  const _Hero({required this.wide});

  @override
  State<_Hero> createState() => _HeroState();
}

class _HeroState extends State<_Hero> with SingleTickerProviderStateMixin {
  static const _animate = !bool.fromEnvironment('FLUTTER_TEST');
  late final _ctl = AnimationController(
      vsync: this, duration: const Duration(seconds: 6));

  @override
  void initState() {
    super.initState();
    if (_animate) _ctl.repeat();
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0B1220), Color(0xFF0D2438), Color(0xFF0E3A52)],
        ),
      ),
      child: AnimatedBuilder(
        animation: _ctl,
        builder: (context, _) => CustomPaint(
          painter: _SeaPainter(t: _ctl.value),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _SeaPainter extends CustomPainter {
  final double t;
  _SeaPainter({required this.t});

  @override
  void paint(Canvas canvas, Size size) {
    // sun / moon
    final sun = Offset(size.width * .78, size.height * .20);
    final glow = Paint()
      ..shader = RadialGradient(colors: [
        V.amber.withValues(alpha: .55),
        V.amber.withValues(alpha: 0),
      ]).createShader(Rect.fromCircle(center: sun, radius: size.width * .3));
    canvas.drawCircle(sun, size.width * .3, glow);
    canvas.drawCircle(sun, size.width * .045, Paint()..color = V.amber);

    // stars
    final rnd = math.Random(7);
    for (var i = 0; i < 26; i++) {
      final x = rnd.nextDouble() * size.width;
      final y = rnd.nextDouble() * size.height * .4;
      final tw = .4 + .6 * math.sin(t * 2 * math.pi + i).abs();
      canvas.drawCircle(
        Offset(x, y),
        .8 + rnd.nextDouble(),
        Paint()..color = Colors.white.withValues(alpha: .35 * tw),
      );
    }

    // layered waves
    const colors = [Color(0x332DD4BF), Color(0x4038BDF8), Color(0x4D2DD4BF)];
    for (var layer = 0; layer < 3; layer++) {
      final path = Path()..moveTo(0, size.height);
      final base = size.height * (0.62 + layer * 0.11);
      final amp = size.height * (0.028 + layer * 0.012);
      final phase = t * 2 * math.pi * (layer + 1) / 3;
      for (var x = 0.0; x <= size.width; x += 6) {
        final y = base +
            math.sin(x / size.width * 2.4 * math.pi + phase) * amp +
            math.sin(x / size.width * 5 * math.pi - phase * 1.7) * amp * .4;
        path.lineTo(x, y);
      }
      path.lineTo(size.width, size.height);
      path.close();
      canvas.drawPath(path, Paint()..color = colors[layer]);
    }

    // tagline
    final tp = TextPainter(
      text: const TextSpan(
        text: 'Planı Excel\'den\nkurtar.',
        style: TextStyle(
          color: Colors.white,
          fontSize: 34,
          height: 1.15,
          fontWeight: FontWeight.w900,
          letterSpacing: -.8,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: size.width * .8);
    tp.paint(canvas, Offset(size.width * .08, size.height * .12));

    final tp2 = TextPainter(
      text: TextSpan(
        text: 'LLM anlar · GA çözer · kod güvence eder',
        style: TextStyle(
          color: V.teal.withValues(alpha: .95),
          fontSize: 13,
          fontWeight: FontWeight.w700,
          letterSpacing: .6,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp2.paint(canvas, Offset(size.width * .08, size.height * .12 + tp.height + 10));
  }

  @override
  bool shouldRepaint(covariant _SeaPainter old) => old.t != t;
}
