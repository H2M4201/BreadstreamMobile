import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// SVG flag for a country code, with a globe for unknown or global regions.
class FlagImage extends StatelessWidget {
  const FlagImage({super.key, required this.code, this.size = 20});

  final String? code;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fallback = SizedBox(
      width: size,
      height: size * 0.75,
      child: Center(
        child: Text('🌐', style: TextStyle(fontSize: size * 0.5)),
      ),
    );
    final cc = code?.toLowerCase();
    if (cc == null || cc.isEmpty || cc == 'global') return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(2),
      child: SvgPicture.asset(
        'assets/flag/$cc.svg',
        width: size,
        height: size * 0.75,
        fit: BoxFit.cover,
        semanticsLabel: cc.toUpperCase(),
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}
