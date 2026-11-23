import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/shell.dart' show StatusBarScrim;
import '../../../core/data/backend.dart';
import '../../../core/data/providers.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/util/format.dart';
import '../../../core/widgets/diorama.dart';
import '../../../core/widgets/hasir.dart';
import '../../../l10n/app_localizations.dart';

/// Screen 1: sign in, or a manager's sign-up that opens the business
/// (optionally seeded with the sample beach club).
class SignInPage extends ConsumerStatefulWidget {
  const SignInPage({super.key});
  @override
  ConsumerState<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends ConsumerState<SignInPage> {
  var signUp = false;
  var busy = false;
  var sample = true;
  String? error;
  final email = TextEditingController();
  final password = TextEditingController();
  final name = TextEditingController();
  final business = TextEditingController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The sample club gets a Turkish name in the Turkish UI.
    if (business.text.isEmpty) business.text = L10n.of(context).sampleBusinessName;
  }

  @override
  void dispose() {
    for (final c in [email, password, name, business]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _go({String? asEmail}) async {
    final l = L10n.of(context);
    final auth = ref.read(authProvider.notifier);
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (asEmail != null) {
        await auth.signIn(asEmail, 'ornek');
      } else if (signUp) {
        if (name.text.trim().isEmpty || business.text.trim().isEmpty || email.text.trim().isEmpty) throw BackendError(l.fillAll);
        if (password.text.length < 8) throw BackendError(l.passwordShort);
        await auth.signUp(
          name: name.text,
          email: email.text,
          password: password.text,
          businessName: business.text,
          withSample: sample,
        );
      } else {
        if (email.text.trim().isEmpty || password.text.isEmpty) throw BackendError(l.fillAll);
        await auth.signIn(email.text.trim(), password.text);
      }
    } on BackendError catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 1000;
    final fake = ref.watch(backendProvider).isFake;
    final form = PaperCard(
      padding: EdgeInsets.all(wide ? 36 : 24),
      child: AutofillGroup(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          SegPills<bool>(
            items: [(false, l.signIn), (true, l.signUpManager)],
            value: signUp,
            expand: true,
            height: 38,
            onChanged: (v) => setState(() {
              signUp = v;
              error = null;
            }),
          ),
          const SizedBox(height: 22),
          if (signUp) ...[
            _Field(controller: name, label: l.yourName, autofill: AutofillHints.name),
            const SizedBox(height: 12),
            _Field(controller: business, label: l.businessName, autofill: AutofillHints.organizationName),
            const SizedBox(height: 12),
          ],
          _Field(controller: email, label: l.email, autofill: AutofillHints.email, keyboard: TextInputType.emailAddress),
          const SizedBox(height: 12),
          _Field(
            controller: password,
            label: l.password,
            autofill: signUp ? AutofillHints.newPassword : AutofillHints.password,
            obscure: true,
            onSubmit: () => _go(),
          ),
          if (signUp) ...[
            const SizedBox(height: 16),
            Tap(
              onTap: () => setState(() => sample = !sample),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: sample ? Hc.sunTint.withValues(alpha: .6) : const Color(0xFFF7F1E7),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: sample ? Hc.sun : Hc.line),
                ),
                child: Row(children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: sample ? Hc.navyDeep : Colors.transparent,
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(color: Hc.navyDeep, width: 1.6),
                    ),
                    child: sample ? const Icon(Icons.check, size: 15, color: Hc.sun) : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(l.startWithSample, style: Ht.sans(14.5, weight: 650)),
                      const SizedBox(height: 2),
                      Text(l.startWithSampleNote, style: Ht.sans(12.5, color: Hc.muted, height: 1.35)),
                    ]),
                  ),
                ]),
              ),
            ),
          ],
          if (error != null) ...[const SizedBox(height: 14), Notice(error!)],
          const SizedBox(height: 22),
          Align(
            alignment: Alignment.centerLeft,
            child: PrimaryPill(label: signUp ? l.createBusiness : l.signIn, busy: busy, onPressed: () => _go()),
          ),
          if (fake) ...[
            const SizedBox(height: 22),
            Container(height: 1, color: Hc.line),
            const SizedBox(height: 16),
            Text(upperOf(context, l.sampleModeTitle), style: Ht.mono(11, spacing: .14, color: Hc.terra, weight: 600)),
            const SizedBox(height: 6),
            Text(l.sampleModeBody, style: Ht.sans(13.5, color: Hc.ink2, height: 1.45)),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              GhostPill(label: l.tryAsManager, height: 40, onPressed: busy ? null : () => _go(asEmail: 'hakan@ornek.club')),
              GhostPill(label: l.tryAsEmployee('Kaan'), height: 40, onPressed: busy ? null : () => _go(asEmail: 'kaan@ornek.club')),
            ]),
          ],
        ]),
      ),
    );

    final title = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Kicker([l.appName, l.courseLine], size: wide ? 12 : 10.5, rule: wide ? 44 : 20),
      SizedBox(height: wide ? 22 : 12),
      Text.rich(
        TextSpan(children: [
          TextSpan(text: '${l.signInTitleA}\n'),
          TextSpan(text: l.signInTitleB, style: Ht.serif(wide ? 104 : 50, italic: true, weight: 340, color: Hc.navy, height: .95, spacing: wide ? -3.5 : -1.5)),
        ]),
        style: Ht.serif(wide ? 104 : 50, weight: 380, height: .95, spacing: wide ? -3.5 : -1.5),
      ),
      SizedBox(height: wide ? 26 : 14),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Text(l.signInLede, style: Ht.sans(wide ? 19 : 15.5, color: Hc.ink2, height: 1.5)),
      ),
    ]);

    final scene = SizedBox(
      width: wide ? 560 : 360,
      height: wide ? 540 : 236,
      child: Stack(clipBehavior: Clip.none, children: [
        if (wide)
          const Positioned.fill(child: WickerArch(topRadius: 280, bottomRadius: 30))
        else
          const Positioned(right: -40, top: 0, child: WickerDisc(size: 236)),
        Positioned.fill(
          child: DioramaScene(
            image: wide ? 'assets/img/diorama-web.png' : 'assets/img/diorama.png',
            anchors: wide ? 'assets/img/diorama-web.json' : 'assets/img/diorama.json',
            naturalWidth: wide ? 1600 : 1170,
            imageLeft: wide ? -16 : -14,
            imageWidth: wide ? 600 : 300,
            imageBottom: wide ? -96 : null,
            imageTop: wide ? null : -16,
            tags: const [],
          ),
        ),
      ]),
    );

    return Scaffold(
      backgroundColor: Hc.plaster,
      body: PlasterBackground(
        tile: wide ? 820 : 520,
        child: SafeArea(
          top: wide,
          bottom: wide,
          child: wide
              ? Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 56, vertical: 40),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1380),
                      child: Masthead(
                        inset: true,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(56, 44, 40, 44),
                          child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            const Row(children: [BrandMark()]),
                            const SizedBox(height: 40),
                            title,
                            const SizedBox(height: 36),
                            ConstrainedBox(constraints: const BoxConstraints(maxWidth: 500), child: form),
                          ]),
                        ),
                        const SizedBox(width: 40),
                        scene,
                      ]),
                        ),
                      ),
                    ),
                  ),
                )
              : Stack(children: [
                ListView(padding: EdgeInsets.only(bottom: 30 + MediaQuery.paddingOf(context).bottom), children: [
                  Masthead(
                    clip: true,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 16, 20, 0),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Row(children: [BrandMark(size: 38)]),
                        const SizedBox(height: 18),
                        title,
                        SizedBox(height: 236, child: OverflowBox(maxWidth: 420, alignment: Alignment.centerLeft, child: scene)),
                      ]),
                    ),
                  ),
                  Padding(padding: const EdgeInsets.fromLTRB(14, 18, 14, 0), child: form),
                ]),
                const Positioned(left: 0, right: 0, top: 0, child: StatusBarScrim()),
              ]),
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.controller, required this.label, this.autofill, this.obscure = false, this.keyboard, this.onSubmit});
  final TextEditingController controller;
  final String label;
  final String? autofill;
  final bool obscure;
  final TextInputType? keyboard;
  final VoidCallback? onSubmit;
  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        obscureText: obscure,
        keyboardType: keyboard,
        autofillHints: autofill == null ? null : [autofill!],
        onSubmitted: onSubmit == null ? null : (_) => onSubmit!(),
        style: Ht.sans(15.5, weight: 500),
        decoration: InputDecoration(labelText: label),
      );
}
