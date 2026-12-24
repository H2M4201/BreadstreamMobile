import 'package:material_ui/material_ui.dart';

class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.size = 36});

  final double size;

  @override
  Widget build(BuildContext context) =>
      Image.asset('assets/brand/BreadStream.png', width: size, height: size, excludeFromSemantics: true);
}
