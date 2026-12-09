import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../brand.dart';

/// شاشة "عن الشركة" وبيانات التواصل.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  Future<void> _open(BuildContext context, String url) async {
    final ok = await launchUrl(Uri.parse(url),
        mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('مش قادر أفتح الرابط — اتأكد من النت')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: CustomScrollView(slivers: [
        SliverToBoxAdapter(child: _Header()),
        SliverToBoxAdapter(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(Brand.about,
                          style: const TextStyle(fontSize: 15, height: 1.8)),
                      const SizedBox(height: 20),
                      Text('خدماتنا الهندسية',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      for (final s in Brand.services)
                        Card(
                          color: scheme.surfaceContainerLow,
                          child: ListTile(
                            leading: Icon(s.$1, color: Brand.accent, size: 30),
                            title: Text(s.$2,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold)),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(s.$3),
                            ),
                          ),
                        ),
                      const SizedBox(height: 20),
                      Text('تواصل معنا',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF25D366),
                            padding: const EdgeInsets.all(16)),
                        onPressed: () => _open(context, Brand.whatsapp),
                        icon: const Icon(Icons.chat),
                        label: const Text('اطلب تصميم لوحتك على واتساب'),
                      ),
                      const SizedBox(height: 8),
                      Row(children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () =>
                                _open(context, 'tel:${Brand.phone}'),
                            icon: const Icon(Icons.call),
                            label: const Directionality(
                                textDirection: TextDirection.ltr,
                                child: Text(Brand.phoneDisplay)),
                          ),
                        ),
                      ]),
                      const SizedBox(height: 8),
                      Row(children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _open(context, Brand.website),
                            icon: const Icon(Icons.language),
                            label: const Text('الموقع'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _open(context, Brand.facebook),
                            icon: const Icon(Icons.facebook),
                            label: const Text('فيسبوك'),
                          ),
                        ),
                      ]),
                      const SizedBox(height: 24),
                      Text(
                        'البحث في الكتب بيشتغل من غير إنترنت.\nأزرار التواصل بس هي اللي محتاجة نت.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: scheme.outline, height: 1.6),
                      ),
                    ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

class _Header extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
          24, MediaQuery.of(context).padding.top + 32, 24, 32),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Brand.navy, Brand.navyLight],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
      ),
      child: Column(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Image.asset('assets/icon.png', width: 88, height: 88),
        ),
        const SizedBox(height: 14),
        const Text(Brand.appName,
            style: TextStyle(
                color: Colors.white,
                fontSize: 28,
                fontWeight: FontWeight.bold,
                letterSpacing: 1)),
        const SizedBox(height: 6),
        const Text(Brand.tagline,
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70, fontSize: 15)),
      ]),
    );
  }
}
