import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config.dart';
import '../../core/design.dart';
import '../../data/repositories.dart';

/// Settings: grouped cards (business, shifts, demand, calendar, team,
/// servers), each row with icon tile and chevron.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final isManager = session?.isManager ?? false;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        GlassCard(
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  gradient: V.brandGradient,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.business, color: Color(0xFF06251F)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Örnek Kıyı Kulübü',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    Text(
                      isManager ? 'Yönetici oturumu · 25 personel' : 'Çalışan oturumu',
                      style: TextStyle(
                          fontSize: 11.5,
                          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .6)),
                    ),
                  ],
                ),
              ),
              const StatusPill('ZİRVE SEZON', color: V.amber, icon: Icons.wb_sunny_outlined),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _group(context, 'PLANLAMA', [
          _row(Icons.schedule_outlined, 'Vardiya saatleri', 'S 08:30-16:30 · A 13:30-21:30 · G etkinlik', V.teal),
          _row(Icons.table_restaurant_outlined, 'Talep tablosu', 'Pozisyon başına S/A ihtiyacı · zirve ekleri açık', V.sky),
          _row(Icons.celebration_outlined, 'Etkinlik geceleri', 'Cumartesi · %60 olasılık (zirve)', V.violet),
          _row(Icons.flag_outlined, 'Özel günler', '15 Temmuz Çarşamba · 30 Ağustos Pazar — izin yok', V.rose),
        ]),
        _group(context, 'EKİP', [
          _row(Icons.badge_outlined, 'Personel yönetimi', '25 kişi · hesap açma / rol / yedeklik', V.teal, locked: !isManager),
          _row(Icons.trending_up_outlined, 'Deneyim seviyeleri', '1-3 arası · anahtar kişiler: Emre, Ali', V.amber),
          _row(Icons.favorite_outline, 'Tercihler', 'Haftalık izin günü tercihleri', V.sky),
        ]),
        _group(context, 'SİSTEM', [
          _row(Icons.dns_outlined, 'Sunucular', 'PocketBase ${AppConfig.pbUrl}\nMotor ${AppConfig.engineUrl}', V.green),
          _row(Icons.key_outlined, 'Güvenlik', 'LLM anahtarı yalnız motor ortamında · APK\'da sır yok', V.rose),
          _row(Icons.language_outlined, 'Dil', 'Türkçe (İngilizce yolda)', V.violet),
          _row(Icons.dark_mode_outlined, 'Tema', 'Sistem ayarını izliyor (açık/koyu)', V.sky),
        ]),
        const SizedBox(height: 6),
        GlassCard(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Icon(Icons.info_outline, size: 14, color: V.sky),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Demo modundasın: değerler örnek senaryodan gelir. Canlı kurulumda bu '
                  'ekran işletmenin gerçek ayarlarını yönetir.',
                  style: TextStyle(
                      fontSize: 11,
                      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .6)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _group(BuildContext context, String title, List<Widget> rows) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
              child: SectionLabel(title),
            ),
            for (final r in rows) r,
          ],
        ),
      ),
    );
  }

  Widget _row(IconData icon, String title, String subtitle, Color color, {bool locked = false}) {
    return Builder(builder: (context) {
      return ListTile(
        enabled: !locked,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        leading: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: color.withValues(alpha: .13),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 17, color: color),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
        subtitle: Text(subtitle,
            style: const TextStyle(fontSize: 11),
            maxLines: 2,
            overflow: TextOverflow.ellipsis),
        trailing: locked
            ? const Icon(Icons.lock_outline, size: 15)
            : Icon(Icons.chevron_right_rounded,
                size: 20,
                color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .4)),
        onTap: () {},
      );
    });
  }
}
