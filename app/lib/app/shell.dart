import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../core/config.dart';
import '../core/data/backend.dart';
import '../core/data/providers.dart';
import '../core/theme/tokens.dart';
import '../core/util/format.dart';
import '../core/widgets/hasir.dart';
import '../core/widgets/hicons.dart';
import '../l10n/app_localizations.dart';

/// Wide (desktop) layout from this width on; below it the phone layout.
const kWide = 1100.0;

bool isWide(BuildContext c) => MediaQuery.sizeOf(c).width >= kWide;

class NavItem {
  const NavItem(this.path, this.label, this.short, this.icon, {this.badge = 0});
  final String path;
  final String label;
  final String short;
  final HIcon icon;
  final int badge;
}

List<NavItem> navItems(L10n l, Session? s, int openRequests) {
  if (s?.isManager ?? true) {
    return [
      NavItem('/plan', l.navPlan, l.navPlanShort, HIcon.calendar),
      NavItem('/kim-nerede', l.navFloors, l.navFloorsShort, HIcon.layers),
      NavItem('/talepler', l.navRequests, l.navRequests, HIcon.chat, badge: openRequests),
      NavItem('/ekip', l.navTeam, l.navTeam, HIcon.people),
      NavItem('/raporlar', l.navReports, l.navReports, HIcon.chart),
    ];
  }
  return [
    NavItem('/haftam', l.navMyWeek, l.navMyWeek, HIcon.user),
    NavItem('/plan', l.navPlanShort, l.navPlanShort, HIcon.calendar),
    NavItem('/kim-nerede', l.navFloors, l.navFloorsShort, HIcon.layers),
    NavItem('/talepler', l.navRequests, l.navRequests, HIcon.chat, badge: openRequests),
  ];
}

/// Open requests that need this user's action.
int openRequestCount(WidgetRef ref) {
  final s = ref.watch(authProvider);
  final list = ref.watch(requestsProvider).value ?? const [];
  if (s == null) return 0;
  if (s.isManager) return list.where((r) => r.open && !r.awaitingCounterpart).length;
  return list.where((r) => r.awaitingCounterpart && r.counterpartId == s.employeeId).length;
}

/// Background and, on phones, the floating tab bar.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.location, required this.child});
  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wide = isWide(context);
    // The tab bar steps aside while the keyboard is up instead of riding
    // on top of it over the page.
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      backgroundColor: Hc.plaster,
      body: PlasterBackground(
        tile: wide ? 820 : 520,
        child: Stack(children: [
          Positioned.fill(child: child),
          if (!wide) const Positioned(left: 0, right: 0, top: 0, child: StatusBarScrim()),
          if (!wide && !typing)
            Positioned(
              left: 14,
              right: 14,
              bottom: 16 + MediaQuery.paddingOf(context).bottom,
              child: _TabBar(location: location),
            ),
        ]),
      ),
    );
  }
}

class _TabBar extends ConsumerWidget {
  const _TabBar({required this.location});
  final String location;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L10n.of(context);
    final items = navItems(l, ref.watch(authProvider), openRequestCount(ref));
    return ClipRRect(
      borderRadius: BorderRadius.circular(33),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          height: 66,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Hc.navyDeep,
            borderRadius: BorderRadius.circular(33),
          ),
          child: Row(children: [
            // The selected tab takes more of the bar, so its label
            // ("Kim nerede") has room inside the pill.
            for (final it in items)
              TweenAnimationBuilder<double>(
                tween: Tween(end: location.startsWith(it.path) ? 1.3 : 1.0),
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                builder: (context, w, child) => Expanded(flex: (w * 1000).round(), child: child!),
                child: Tap(
                  onTap: () => context.go(it.path),
                  child: _TabItem(item: it, on: location.startsWith(it.path)),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

class _TabItem extends StatelessWidget {
  const _TabItem({required this.item, required this.on});
  final NavItem item;
  final bool on;
  @override
  Widget build(BuildContext context) {
    final fg = on ? Hc.navyDeep : const Color(0xFFB9C6D3);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(27),
        gradient: on
            ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Hc.sunLight, Hc.sun])
            : null,
      ),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        HIconView(item.icon, size: 20, color: fg, stroke: on ? 2 : 1.8),
        const SizedBox(height: 3),
        // The label alone, no count, and it shrinks a little rather than
        // lose its last letters on a narrow phone ("Kim nerede").
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              item.short,
              maxLines: 1,
              softWrap: false,
              style: Ht.sans(11, weight: on ? 750 : 600, color: fg),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Scrolling page body with the concept's header (desktop: brand, nav pill,
/// clock, bell, avatar; phone: mark, clock, avatar) and footer.
///
/// The header and the page's [hero] (kicker, big title, intro line, hero
/// figures) stand on the [Masthead], a clean sheet; [children] are the cards
/// below it on the page ground. This is where the app's rule lives that the
/// paper grain is background only and no text sits on it.
class PageFrame extends ConsumerWidget {
  const PageFrame({super.key, required this.location, this.hero, required this.children});
  final String location;
  final Widget? hero;
  final List<Widget> children;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wide = isWide(context);
    final pad = MediaQuery.paddingOf(context);
    if (!wide) {
      return CustomScrollView(controller: _demoScroll(), slivers: [
        SliverToBoxAdapter(
          child: Masthead(
            child: Padding(
              padding: EdgeInsets.only(top: pad.top + 16, bottom: hero == null ? 16 : 24),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: PhoneHeader(location: location)),
                ?hero,
              ]),
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.only(top: 18, bottom: 110 + pad.bottom),
          sliver: SliverList.list(children: children),
        ),
      ]);
    }
    return CustomScrollView(controller: _demoScroll(), slivers: [
      SliverToBoxAdapter(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1456),
            child: Padding(
              // The sheet reaches 24 px past the content column on both
              // sides, so the hero text lines up with the cards below it.
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Masthead(
                  inset: true,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(24, 22, 24, hero == null ? 22 : 44),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      DesktopHeader(location: location),
                      ?hero,
                    ]),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const SizedBox(height: 30),
                    const WeaveBand(),
                    const SizedBox(height: 34),
                    ...children,
                    const _Footer(),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    ]);
  }
}

/// Keeps the phone's status bar on the sheet colour while a page scrolls
/// under it, so the clock never sits on moving text.
class StatusBarScrim extends StatelessWidget {
  const StatusBarScrim({super.key});
  @override
  Widget build(BuildContext context) =>
      IgnorePointer(child: Container(height: MediaQuery.paddingOf(context).top, color: Hc.sheet));
}

/// A short message in place of a hero (no plan yet, still loading).
class HeroMessage extends StatelessWidget {
  const HeroMessage({super.key, this.text});
  final String? text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(20, isWide(context) ? 90 : 48, 20, isWide(context) ? 60 : 30),
        child: Center(
          child: text == null
              ? const CircularProgressIndicator(color: Hc.navy)
              : Text(text!, textAlign: TextAlign.center, style: Ht.sans(16, color: Hc.muted)),
        ),
      );
}

/// DEMO_SCROLL: jump down once the page has its data (screenshots only).
ScrollController? _demoScroll() {
  if (AppConfig.demoScroll == 0) return null;
  final c = ScrollController();
  Future<void>.delayed(const Duration(seconds: 3), () {
    if (c.hasClients) c.jumpTo(AppConfig.demoScroll.toDouble().clamp(0, c.position.maxScrollExtent));
  });
  return c;
}

class DesktopHeader extends ConsumerWidget {
  const DesktopHeader({super.key, required this.location});
  final String location;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L10n.of(context);
    final s = ref.watch(authProvider);
    final club = ref.watch(clubProvider).value;
    final items = navItems(l, s, openRequestCount(ref));
    return Padding(
      padding: EdgeInsets.zero,
      child: Row(children: [
        Tap(
          onTap: () => context.go(items.first.path),
          child: Row(children: [
            const BrandMark(),
            const SizedBox(width: 12),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.appName, style: Ht.serif(24, weight: 600, height: 1, spacing: -.24, opsz: 72)),
              const SizedBox(height: 4),
              Text(upperTr(club?.name ?? ''), style: Ht.mono(10.5, spacing: .14)),
            ]),
          ]),
        ),
        const SizedBox(width: 46),
        _NavPill(items: items, location: location),
        const Spacer(),
        const _HeaderClock(),
        const SizedBox(width: 12),
        RoundIconButton(HIcon.bell, tooltip: l.notifications, onTap: () => context.go('/talepler')),
        const SizedBox(width: 12),
        _AccountMenu(session: s),
      ]),
    );
  }
}

class _NavPill extends StatelessWidget {
  const _NavPill({required this.items, required this.location});
  final List<NavItem> items;
  final String location;
  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: Hc.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: const Color(0x1214212F)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            for (final it in items)
              Tap(
                onTap: () => context.go(it.path),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  decoration: BoxDecoration(
                    color: location.startsWith(it.path) ? Hc.ink : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(children: [
                    Text(it.label,
                        style: Ht.sans(14.5,
                            weight: 550, color: location.startsWith(it.path) ? Hc.cream : Hc.ink2)),
                    if (it.badge > 0) ...[const SizedBox(width: 8), CountDot(it.badge)],
                  ]),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

class _HeaderClock extends ConsumerWidget {
  const _HeaderClock({this.height = 40, this.short = false});
  final double height;
  final bool short;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L10n.of(context);
    final week = ref.watch(activeWeekProvider);
    if (ref.watch(backendProvider).isFake) {
      return ClockPill(short ? l.liveSample : '${l.liveSample} · ${weekRangeShort(l, week)}', height: height);
    }
    final now = ref.watch(clockProvider).toLocal();
    final day = upperOf(context, dayShort(l)[now.weekday - 1]);
    final text = short ? '$day ${hm(now)}' : '$day ${now.day} ${upperOf(context, DateFormat.MMM(localeOf(context)).format(now))} · ${hm(now)}';
    return ClockPill(text, height: height);
  }
}

class _AccountMenu extends ConsumerWidget {
  const _AccountMenu({required this.session, this.size = 42});
  final Session? session;
  final double size;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L10n.of(context);
    final s = session;
    return PopupMenuButton<String>(
      key: const ValueKey('account-menu'),
      tooltip: s?.name ?? '',
      offset: Offset(0, size + 8),
      color: Hc.paper,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      onSelected: (v) async {
        if (v == 'out') await ref.read(authProvider.notifier).signOut();
        if (v == 'lang') await ref.read(appLocaleProvider.notifier).toggle();
        if (v == 'settings' && context.mounted) context.go('/ayarlar');
      },
      itemBuilder: (_) => [
        PopupMenuItem<String>(
          enabled: false,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s?.name ?? '', style: Ht.sans(15, weight: 650)),
            Text(s?.isManager ?? false ? l.roleManager : l.roleEmployee, style: Ht.sans(12.5, color: Hc.muted)),
          ]),
        ),
        if (s?.isManager ?? false)
          PopupMenuItem<String>(
            value: 'settings',
            child: Row(children: [
              const HIconView(HIcon.edit, size: 18),
              const SizedBox(width: 10),
              Text(l.settings, style: Ht.sans(14.5, weight: 550)),
            ]),
          ),
        PopupMenuItem<String>(
          value: 'lang',
          child: Row(children: [
            const HIconView(HIcon.chat, size: 18),
            const SizedBox(width: 10),
            Text(l.switchLanguage, style: Ht.sans(14.5, weight: 550)),
          ]),
        ),
        PopupMenuItem<String>(
          value: 'out',
          child: Row(children: [
            const HIconView(HIcon.logout, size: 18),
            const SizedBox(width: 10),
            Text(l.signOut, style: Ht.sans(14.5, weight: 550)),
          ]),
        ),
      ],
      child: s?.isManager ?? false
          ? OwnerAvatar((s?.name ?? '?').characters.first, size: size)
          : Container(
              width: size,
              height: size,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  color: Hc.navy, shape: BoxShape.circle, boxShadow: const [BoxShadow(color: Color(0xE6FFFDF9), spreadRadius: 3)]),
              child: Text((s?.name ?? '?').characters.first, style: Ht.sans(size * .36, weight: 700, color: Colors.white)),
            ),
    );
  }
}

class PhoneHeader extends ConsumerWidget {
  const PhoneHeader({super.key, required this.location});
  final String location;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Row(children: [
      const BrandMark(size: 38),
      const Spacer(),
      const _HeaderClock(height: 34, short: true),
      const SizedBox(width: 10),
      _AccountMenu(session: ref.watch(authProvider), size: 38),
    ]);
  }
}

class _Footer extends ConsumerWidget {
  const _Footer();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L10n.of(context);
    final club = ref.watch(clubProvider).value;
    final cur = ref.watch(currentScheduleProvider);
    final b = ref.watch(backendProvider);
    final right = [
      if (cur != null) l.footerPlanVersion(cur.version),
      if (cur?.updated != null) l.footerUpdated(dmHm(context, cur!.updated!)),
      if (b.isFake) l.footerSampleMode,
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 34, 0, 40),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        GroundLabel(upperTr('${l.appName} · ${club?.name ?? ''}')),
        if (right.isNotEmpty) GroundLabel(upperTr(right)),
      ]),
    );
  }
}
