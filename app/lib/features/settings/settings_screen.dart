import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config.dart';
import '../../data/repositories.dart';

/// Settings: business, shift hours, demand table, event nights, special
/// days, employee management (manager), language note (plan §12-8).
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    return ListView(
      children: [
        ListTile(
          leading: const Icon(Icons.business),
          title: const Text('İşletme'),
          subtitle: Text(session?.business ?? '-'),
        ),
        ListTile(
          leading: const Icon(Icons.schedule),
          title: const Text('Vardiya saatleri'),
          subtitle: const Text('S 08:30-16:30 · A 13:30-21:30 · G etkinlik geceleri'),
        ),
        ListTile(
          leading: const Icon(Icons.table_restaurant),
          title: const Text('Talep tablosu'),
          subtitle: const Text('Pozisyon başına S/A personel ihtiyacı'),
        ),
        ListTile(
          leading: const Icon(Icons.celebration),
          title: const Text('Etkinlik geceleri & özel günler'),
          subtitle: const Text('Cumartesi etkinlikleri, 15 Temmuz, 30 Ağustos'),
        ),
        ListTile(
          leading: const Icon(Icons.people),
          title: const Text('Çalışan yönetimi'),
          subtitle: const Text('Çalışan hesabı açma (yönetici)'),
          enabled: session?.isManager ?? false,
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.dns),
          title: const Text('Sunucular'),
          subtitle: Text('PB ${AppConfig.pbUrl}\nMotor ${AppConfig.engineUrl}'),
        ),
        ListTile(
          leading: const Icon(Icons.language),
          title: const Text('Dil'),
          subtitle: const Text('Türkçe (İngilizce hazırlanıyor)'),
        ),
      ],
    );
  }
}
