import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'api.dart';
import 'screens/auth.dart';
import 'screens/home.dart';
import 'ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Api.restore();
  runApp(const MazayaApp());
}

final _navigator = GlobalKey<NavigatorState>();

class MazayaApp extends StatefulWidget {
  const MazayaApp({super.key});

  @override
  State<MazayaApp> createState() => _MazayaAppState();
}

class _MazayaAppState extends State<MazayaApp> {
  @override
  void initState() {
    super.initState();
    Api.onSignedOut = () {
      _navigator.currentState?.popUntil((r) => r.isFirst);
      setState(() {});
    };
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: language,
    builder: (context, code, _) => MaterialApp(
      title: tr('مزايا', 'Mazaya'),
      navigatorKey: _navigator,
      debugShowCheckedModeBanner: false,
      locale: Locale(code),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        fontFamily: 'Cairo',
        colorScheme: ColorScheme.fromSeed(
          seedColor: navy,
        ).copyWith(primary: navy, onPrimary: Colors.white, secondary: gold, surface: Colors.white),
        scaffoldBackgroundColor: pearl,
        appBarTheme: const AppBarTheme(backgroundColor: navy, foregroundColor: Colors.white),
        inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder(), isDense: true),
        cardTheme: const CardThemeData(color: Colors.white, elevation: .5, margin: EdgeInsets.only(bottom: 10)),
      ),
      // a phone layout, also in a wide browser window
      builder: (context, child) => ColoredBox(
        color: const Color(0xFFE4E0D8),
        child: Center(
          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 480), child: child),
        ),
      ),
      // keyed by server: nothing half-filled from one server survives a switch to another
      home: Api.token == null
          ? AuthScreen(key: ValueKey(Api.baseUrl), onSignedIn: () => setState(() {}))
          : const Home(),
    ),
  );
}
