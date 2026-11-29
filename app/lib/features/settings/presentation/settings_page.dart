import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/shell.dart';
import '../../../core/data/backend.dart';
import '../../../core/data/providers.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/hasir.dart';
import '../../../core/widgets/hicons.dart';
import '../../../l10n/app_localizations.dart';
import '../../club/domain/club.dart';
import '../../schedule/presentation/widgets/roster.dart' show staffRole;

/// Manager settings: the business name, shift times (read-only), the staff
/// list with add / deactivate, and employee accounts.
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L10n.of(context);
    final wide = isWide(context);
    final club = ref.watch(clubProvider).value;
    final staff = ref.watch(staffProvider).value ?? const <Employee>[];
    final accounts = ref.watch(staffAccountsProvider).value ?? const <String, String>{};
    if (club == null) {
      return const PageFrame(location: '/ayarlar', hero: HeroMessage(), children: []);
    }
    final head = Padding(
      padding: EdgeInsets.fromLTRB(wide ? 0 : 20, wide ? 44 : 18, wide ? 0 : 20, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Kicker([l.settings, club.name], size: wide ? 12 : 11, rule: wide ? 44 : 20),
        SizedBox(height: wide ? 22 : 8),
        Text.rich(TextSpan(children: [
          TextSpan(text: '${l.settingsTitleA} '),
          TextSpan(text: l.settingsTitleB, style: Ht.serif(wide ? 96 : 46, italic: true, weight: 340, color: Hc.navy, spacing: wide ? -3 : -1.4)),
        ]), style: Ht.serif(wide ? 96 : 46, weight: 380, height: .95, spacing: wide ? -3 : -1.4)),
      ]),
    );
    final left = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _BusinessCard(name: club.name),
      const SizedBox(height: 20),
      _ShiftsCard(config: club.config),
    ]);
    final team = _StaffCard(staff: staff, accounts: accounts, config: club.config);
    final needsTeam = club.needsTeamSetup;
    return PageFrame(location: '/ayarlar', hero: head, children: [
      if (wide) ...[
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 420, child: left),
          const SizedBox(width: 28),
          Expanded(child: team),
        ]),
      ] else
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Column(children: [
            needsTeam ? team : left,
            const SizedBox(height: 16),
            needsTeam ? left : team,
          ]),
        ),
    ]);
  }
}

void _toast(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(msg),
    backgroundColor: error ? Hc.terraInk : Hc.navyDeep,
    width: isWide(context) ? 460 : null,
  ));
}

class _BusinessCard extends ConsumerStatefulWidget {
  const _BusinessCard({required this.name});
  final String name;
  @override
  ConsumerState<_BusinessCard> createState() => _BusinessCardState();
}

class _BusinessCardState extends ConsumerState<_BusinessCard> {
  late final ctl = TextEditingController(text: widget.name);
  var busy = false;

  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return PaperCard(
      padding: const EdgeInsets.all(24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(l.business, style: Ht.serif(22, weight: 480)),
        const SizedBox(height: 14),
        TextField(controller: ctl, decoration: InputDecoration(labelText: l.businessName), style: Ht.sans(15.5, weight: 500)),
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: PrimaryPill(
            label: l.save,
            height: 44,
            icon: HIcon.check,
            busy: busy,
            onPressed: () async {
              final name = ctl.text.trim();
              if (name.isEmpty) return;
              setState(() => busy = true);
              try {
                await ref.read(backendProvider).renameBusiness(name);
                ref.invalidate(clubProvider);
                if (context.mounted) _toast(context, l.saved);
              } on BackendError catch (e) {
                if (context.mounted) _toast(context, e.message, error: true);
              } finally {
                if (mounted) setState(() => busy = false);
              }
            },
          ),
        ),
      ]),
    );
  }
}

int _shiftOrder(String code) => switch (code) { 'MORNING' => 0, 'EVENING' => 1, 'NIGHT' => 2, _ => 3 };

class _ShiftsCard extends StatelessWidget {
  const _ShiftsCard({required this.config});
  final ClubConfig config;
  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final shifts = (config.raw['shifts'] as Map?)?.cast<String, dynamic>() ?? const {};
    String name(String code) => switch (code) {
          'MORNING' => l.shiftMorning,
          'EVENING' => l.shiftEvening,
          'NIGHT' => l.shiftNight,
          _ => code,
        };
    return PaperCard(
      padding: const EdgeInsets.all(24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(l.shiftTimes, style: Ht.serif(22, weight: 480)),
        const SizedBox(height: 4),
        Text(l.shiftTimesNote, style: Ht.sans(13, color: Hc.muted)),
        const SizedBox(height: 10),
        // Always in the order of the day, whatever order the settings list them in.
        for (final e in shifts.entries.toList()
          ..sort((a, b) => _shiftOrder(a.key).compareTo(_shiftOrder(b.key))))
          Container(
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Hc.line2))),
            child: Row(children: [
              Expanded(child: Text(name(e.key), style: Ht.sans(14.5, weight: 650))),
              Text('${(e.value as Map)['start']}–${(e.value as Map)['end']}', style: Ht.mono(13, spacing: 0, color: Hc.ink2)),
            ]),
          ),
        const SizedBox(height: 10),
        Text(l.overtimeRule(config.otMaxDay, config.otMaxWeek, config.otSeasonCap.round()),
            style: Ht.sans(13, color: Hc.muted, height: 1.4)),
      ]),
    );
  }
}

class _StaffCard extends ConsumerWidget {
  const _StaffCard({required this.staff, required this.accounts, required this.config});
  final List<Employee> staff;
  final Map<String, String> accounts;
  final ClubConfig config;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L10n.of(context);
    final wide = isWide(context);
    final b = ref.read(backendProvider);
    String role(Employee e) => e.isOwner ? l.ownerLower : staffRole(l, config, e);
    // The owner first, then the groups in the order the plan lists them.
    final given = {for (final (i, e) in this.staff.indexed) e.id: i};
    final staff = [...this.staff]..sort((x, y) {
        int rank(Employee e) => (e.isOwner ? -1 : ClubConfig.groupOf(e).index) * 1000 + given[e.id]!;
        return rank(x).compareTo(rank(y));
      });
    return PaperCard(
      clip: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: EdgeInsets.fromLTRB(wide ? 28 : 18, 24, wide ? 28 : 18, 10),
          child: Row(children: [
            Expanded(
              child: Text.rich(TextSpan(children: [
                TextSpan(text: '${l.team} '),
                TextSpan(text: l.peopleCount(staff.where((e) => e.active).length),
                    style: Ht.serif(24, italic: true, weight: 350, color: Hc.muted)),
              ]), style: Ht.serif(28, weight: 450, height: 1)),
            ),
            GhostPill(
              label: l.addPerson,
              icon: HIcon.plus,
              height: 40,
              onPressed: () async {
                final e = await showDialog<Employee>(context: context, builder: (_) => _PersonDialog(config: config, staff: staff));
                if (e == null) return;
                try {
                  await b.saveEmployee(e, asNew: true);
                  ref.invalidate(clubProvider);
                } on BackendError catch (err) {
                  if (context.mounted) _toast(context, err.message, error: true);
                }
              },
            ),
          ]),
        ),
        for (final e in staff)
          Opacity(
            opacity: e.active ? 1 : .5,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: wide ? 28 : 18, vertical: 10),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Hc.line2))),
              child: Row(children: [
                e.isOwner ? OwnerAvatar(e.initial, size: 32) : Initial(e.initial, size: 32),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Flexible(child: Text(e.name, overflow: TextOverflow.ellipsis, style: Ht.sans(15, weight: 650))),
                      // Beside the buttons a phone has no room for the role
                      // here; it leads the line below instead of being cut.
                      if (wide) ...[
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(role(e), overflow: TextOverflow.ellipsis, style: Ht.sans(12.5, color: Hc.muted)),
                        ),
                      ],
                    ]),
                    Text.rich(
                      TextSpan(children: [
                        // "Hesap aç" beside the line already says there is no account.
                        if (!wide) TextSpan(text: role(e), style: Ht.sans(12, color: Hc.muted)),
                        if (!wide && accounts.containsKey(e.id)) const TextSpan(text: ' · '),
                        if (wide || accounts.containsKey(e.id) || e.isOwner)
                          TextSpan(text: accounts[e.id] ?? (wide ? e.positions.map(config.label).join(' · ') : (e.isOwner ? '' : l.noAccount))),
                      ]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Ht.sans(12, color: accounts.containsKey(e.id) ? Hc.ok : Hc.muted),
                    ),
                  ]),
                ),
                if (!accounts.containsKey(e.id) && !e.isOwner && e.active)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: GhostPill(
                      label: l.openAccount,
                      height: 34,
                      onPressed: () async {
                        final r = await showDialog<(String, String)>(context: context, builder: (_) => _AccountDialog(person: e));
                        if (r == null) return;
                        try {
                          await b.createEmployeeAccount(e, r.$1, r.$2);
                          ref.invalidate(staffAccountsProvider);
                          if (context.mounted) _toast(context, l.accountCreated(e.name));
                        } on BackendError catch (err) {
                          if (context.mounted) _toast(context, err.message, error: true);
                        }
                      },
                    ),
                  ),
                if (!e.isOwner)
                  Tooltip(
                    message: e.active ? l.deactivate : l.activate,
                    child: Switch(
                      value: e.active,
                      activeThumbColor: Hc.sun,
                      activeTrackColor: Hc.navyDeep,
                      onChanged: (v) async {
                        if (!v) {
                          final confirmed = await showDialog<bool>(
                            context: context,
                            builder: (dialogContext) => AlertDialog(
                              backgroundColor: Hc.paper,
                              title: Text(l.confirmDeactivate(e.name), style: Ht.serif(26, weight: 450)),
                              content: Text(l.deactivateNote, style: Ht.sans(14, color: Hc.ink2, height: 1.4)),
                              actions: [
                                GhostPill(label: l.cancel, height: 44, onPressed: () => Navigator.pop(dialogContext)),
                                PrimaryPill(
                                  label: l.deactivate,
                                  height: 44,
                                  icon: HIcon.check,
                                  onPressed: () => Navigator.pop(dialogContext, true),
                                ),
                              ],
                            ),
                          );
                          if (confirmed != true || !context.mounted) return;
                        }
                        try {
                          await b.saveEmployee(e.copyWith(active: v));
                          ref.invalidate(clubProvider);
                        } on BackendError catch (err) {
                          if (context.mounted) _toast(context, err.message, error: true);
                        }
                      },
                    ),
                  ),
              ]),
            ),
          ),
        const SizedBox(height: 10),
      ]),
    );
  }
}

class _PersonDialog extends StatefulWidget {
  const _PersonDialog({required this.config, required this.staff});
  final ClubConfig config;
  final List<Employee> staff;
  @override
  State<_PersonDialog> createState() => _PersonDialogState();
}

class _PersonDialogState extends State<_PersonDialog> {
  static const _defaultPositions = <String, List<String>>{
    'OWNER': ['CASH', 'OFFICE'],
    'COOK': ['KITCHEN', 'DISH', 'BAR'],
    'DISHWASHER': ['DISH'],
    'BARTENDER': ['BAR'],
    'CASHIER': ['CASH'],
    'HOST': ['RECEPTION'],
    'RESTAURANT_WAITER': ['RESTAURANT'],
    'POOL': ['FLOOR_LOW', 'FLOOR_MID', 'RUNNER', 'RECEPTION'],
    'SECURITY': ['SECURITY'],
    'GROUNDS': ['GROUNDS'],
    'HR': ['OFFICE'],
    'NIGHT_WATCH': ['NIGHT_WATCH'],
  };

  final name = TextEditingController();
  late final roles = {
    if (!widget.staff.any((e) => e.isOwner)) 'OWNER',
    for (final g in StaffGroup.values)
      ...{for (final e in widget.staff) if (!e.isOwner && ClubConfig.groupOf(e) == g) e.role},
    for (final entry in _defaultPositions.entries)
      if (entry.key != 'OWNER' && entry.value.any(widget.config.positions.containsKey)) entry.key,
  };
  late String role = roles.first;
  late final positions = positionsFor(role);
  int experience = 1;

  Set<String> positionsFor(String role) {
    final existing = widget.staff.where((e) => e.role == role).expand((e) => e.positions).toSet();
    return existing.isNotEmpty
        ? existing
        : (_defaultPositions[role] ?? const <String>[]).where(widget.config.positions.containsKey).toSet();
  }

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final cfg = widget.config;
    void pickRole(String r) {
      setState(() {
        role = r;
        positions
          ..clear()
          ..addAll(positionsFor(r));
      });
    }

    // A role is named the way the staff list names its members ("Havuz",
    // "Mutfak"), never by its code; the chef's own title is not the role's.
    String roleName(String r) {
      if (r == 'OWNER') return l.roleOwner;
      final member = widget.staff.where((e) => e.role == r && !e.tags.contains('chef')).firstOrNull;
      final example = member ?? Employee(id: '', name: '', role: r, positions: positionsFor(r).toList());
      return staffRole(l, cfg, example);
    }

    final owner = role == 'OWNER';
    final nightWatch = role == 'NIGHT_WATCH';
    return AlertDialog(
      backgroundColor: Hc.paper,
      title: Text(l.addPerson, style: Ht.serif(26, weight: 450)),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          // Room for the field's floating label, which the scroll edge cut.
          padding: const EdgeInsets.only(top: 8),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            TextField(controller: name, decoration: InputDecoration(labelText: l.yourNamePerson), onChanged: (_) => setState(() {})),
            const SizedBox(height: 14),
            Text(l.role, style: Ht.sans(13, weight: 650, color: Hc.ink2)),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final r in roles)
                ChoiceChip(
                  label: Text(roleName(r), style: Ht.sans(13, color: r == role ? Hc.cream : Hc.ink)),
                  selected: r == role,
                  selectedColor: Hc.navyDeep,
                  backgroundColor: const Color(0xFFF7F1E7),
                  visualDensity: VisualDensity.compact,
                  showCheckmark: false,
                  onSelected: (_) => pickRole(r),
                ),
            ]),
            if (!owner) ...[
              if (!nightWatch) ...[
                const SizedBox(height: 14),
                Text(l.editPosition, style: Ht.sans(13, weight: 650, color: Hc.ink2)),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final p in cfg.positions.keys.where((p) => p != 'NIGHT_WATCH'))
                    FilterChip(
                      label: Text(cfg.label(p), style: Ht.sans(13, color: positions.contains(p) ? Hc.cream : Hc.ink)),
                      selected: positions.contains(p),
                      selectedColor: Hc.navyDeep,
                      backgroundColor: const Color(0xFFF7F1E7),
                      visualDensity: VisualDensity.compact,
                      showCheckmark: false,
                      onSelected: (v) => setState(() => v ? positions.add(p) : positions.remove(p)),
                    ),
                ]),
              ],
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: Text(l.experience, style: Ht.sans(13, weight: 650, color: Hc.ink2))),
                SegPills<int>(items: const [(1, '1'), (2, '2'), (3, '3')], value: experience, onChanged: (v) => setState(() => experience = v)),
              ]),
            ],
          ]),
        ),
      ),
      actions: [
        GhostPill(label: l.cancel, height: 44, onPressed: () => Navigator.pop(context)),
        PrimaryPill(
          label: l.save,
          height: 44,
          icon: HIcon.check,
          onPressed: name.text.trim().isEmpty || positions.isEmpty
              ? null
              : () => Navigator.pop(
                    context,
                    Employee(
                      id: '',
                      name: name.text.trim(),
                      role: role,
                      positions: positions.toList(),
                      primary: positions.first,
                      experience: experience,
                      planned: role != 'OWNER',
                      tags: switch (role) {
                        'OWNER' => const ['owner', 'last_resort_cash'],
                        'HR' => const ['morning_only', 'newcomer'],
                        'NIGHT_WATCH' => const ['night_only'],
                        _ => const ['newcomer'],
                      },
                    ),
                  ),
        ),
      ],
    );
  }
}

class _AccountDialog extends StatefulWidget {
  const _AccountDialog({required this.person});
  final Employee person;
  @override
  State<_AccountDialog> createState() => _AccountDialogState();
}

class _AccountDialogState extends State<_AccountDialog> {
  final email = TextEditingController();
  final password = TextEditingController();

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return AlertDialog(
      backgroundColor: Hc.paper,
      title: Text(l.accountFor(widget.person.name), style: Ht.serif(26, weight: 450)),
      content: SizedBox(
        width: 400,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l.accountNote, style: Ht.sans(13.5, color: Hc.ink2, height: 1.4)),
          const SizedBox(height: 14),
          TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: InputDecoration(labelText: l.email), onChanged: (_) => setState(() {})),
          const SizedBox(height: 12),
          TextField(controller: password, decoration: InputDecoration(labelText: l.firstPassword), onChanged: (_) => setState(() {})),
        ]),
      ),
      actions: [
        GhostPill(label: l.cancel, height: 44, onPressed: () => Navigator.pop(context)),
        PrimaryPill(
          label: l.openAccount,
          height: 44,
          icon: HIcon.check,
          onPressed: !email.text.contains('@') || password.text.length < 8
              ? null
              : () => Navigator.pop(context, (email.text.trim(), password.text)),
        ),
      ],
    );
  }
}

