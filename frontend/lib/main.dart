import 'package:material_ui/material_ui.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'brand.dart';
import 'features/auth/repository.dart';
import 'features/auth/state.dart';
import 'features/auth/view.dart';

void main() => runApp(
  Kharcha(
    AuthState(AuthRepository(Api(http.Client()), const FlutterSecureStorage())),
  ),
);

class Kharcha extends StatelessWidget {
  final AuthState state;
  const Kharcha(this.state, {super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Kharcha',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      fontFamily: 'Inter',
      colorScheme: ColorScheme.fromSeed(seedColor: pine, primary: pine)
          .copyWith(
            surface: Colors.white,
            onSurface: const Color(0xff172b26),
            onSurfaceVariant: const Color(0xff63716b),
            secondary: const Color(0xff216b50),
            primaryContainer: const Color(0xffe8f3ec),
            outlineVariant: const Color(0xffe2e7e3),
          ),
      appBarTheme: const AppBarTheme(
        backgroundColor: pine,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          fontFamily: 'Manrope',
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        titleTextStyle: const TextStyle(
          fontFamily: 'Manrope',
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: pine,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: Colors.white,
        margin: const EdgeInsets.symmetric(vertical: 6),
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: Color(0xffe2e7e3)),
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),

      scaffoldBackgroundColor: const Color(0xfff5f6f5),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        enabledBorder: OutlineInputBorder(
          borderSide: BorderSide(color: Color(0xffd2dbd6)),
          borderRadius: BorderRadius.all(Radius.circular(8)),
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(8)),
        ),
      ),
    ),
    home: AuthView(state),
  );
}
