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
      colorScheme: ColorScheme.fromSeed(seedColor: pine, primary: pine),
      scaffoldBackgroundColor: const Color(0xfff5f6f5),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
      ),
    ),
    home: AuthView(state),
  );
}
