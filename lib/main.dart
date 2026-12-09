import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'brand.dart';
import 'screens/about_screen.dart';
import 'screens/library_screen.dart';
import 'screens/search_screen.dart';
import 'services/library_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LibraryService.instance.init();
  runApp(const AutoControlApp());
}

class AutoControlApp extends StatelessWidget {
  const AutoControlApp({super.key});

  ThemeData _theme(Brightness b) {
    final dark = b == Brightness.dark;
    var scheme = ColorScheme.fromSeed(seedColor: Brand.navy, brightness: b);
    scheme = scheme.copyWith(
      primary: dark ? const Color(0xFF9CC3F5) : Brand.navy,
      onPrimary: dark ? Brand.navy : Colors.white,
      tertiary: Brand.accent,
      tertiaryContainer: dark ? const Color(0xFF5C2A00) : const Color(0xFFFFE0CC),
      onTertiaryContainer: dark ? const Color(0xFFFFDBC8) : const Color(0xFF4A1E00),
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      appBarTheme: const AppBarTheme(
        backgroundColor: Brand.navy,
        foregroundColor: Colors.white,
        centerTitle: false,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: Brand.accent,
        foregroundColor: Colors.white,
      ),
      progressIndicatorTheme:
          const ProgressIndicatorThemeData(color: Brand.accent),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: Brand.appName,
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      home: const HomeShell(),
    );
  }
}

/// الهيكل الرئيسي: بحث • المكتبة • عن الشركة.
/// على الموبايل شريط تحت، وعلى اللابتوب شريط جانبي.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  void _goToLibrary() => setState(() => _index = 1);

  @override
  Widget build(BuildContext context) {
    final pages = [
      SearchScreen(onOpenLibrary: _goToLibrary),
      const LibraryScreen(),
      const AboutScreen(),
    ];

    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth >= 800;
      if (wide) {
        return Scaffold(
          body: Row(children: [
            NavigationRail(
              selectedIndex: _index,
              onDestinationSelected: (i) => setState(() => _index = i),
              labelType: NavigationRailLabelType.all,
              leading: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.asset('assets/icon.png', width: 48, height: 48),
                ),
              ),
              destinations: const [
                NavigationRailDestination(
                    icon: Icon(Icons.search), label: Text('بحث')),
                NavigationRailDestination(
                    icon: Icon(Icons.local_library_outlined),
                    selectedIcon: Icon(Icons.local_library),
                    label: Text('المكتبة')),
                NavigationRailDestination(
                    icon: Icon(Icons.info_outline),
                    selectedIcon: Icon(Icons.info),
                    label: Text('تواصل معنا')),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: IndexedStack(index: _index, children: pages)),
          ]),
        );
      }
      return Scaffold(
        body: IndexedStack(index: _index, children: pages),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (i) => setState(() => _index = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.search), label: 'بحث'),
            NavigationDestination(
                icon: Icon(Icons.local_library_outlined),
                selectedIcon: Icon(Icons.local_library),
                label: 'المكتبة'),
            NavigationDestination(
                icon: Icon(Icons.info_outline),
                selectedIcon: Icon(Icons.info),
                label: 'تواصل معنا'),
          ],
        ),
      );
    });
  }
}
