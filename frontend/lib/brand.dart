import 'package:material_ui/material_ui.dart';

const pine = Color(0xff123d34);
Widget logo(double size) => ClipRRect(
  borderRadius: BorderRadius.circular(size / 5),
  child: Image.asset(
    'assets/logo.png',
    width: size,
    height: size,
    excludeFromSemantics: true,
  ),
);
