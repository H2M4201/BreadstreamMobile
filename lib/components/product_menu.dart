import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../i18n.dart';
import '../theme/palette.dart';

/// Product corners of each app's logo, each cropped to fill the same square.
const _glyphs = {
  'breadstream':
      '<svg viewBox="482 -18 183 183"><g fill="none" stroke="#0DEFE1" stroke-width="33.1" stroke-linecap="round">'
      '<path d="M500.2,87.9A58.6,58.6 0 0 1 558.9,146.5"/><path d="M500.2,44.0A102.6,102.6 0 0 1 602.8,146.5"/>'
      '<path d="M500.2,0.0A146.5,146.5 0 0 1 646.8,146.5"/></g></svg>',
  'breadcall':
      '<svg viewBox="503 3 141 141"><path fill="#0DEFE1" transform="translate(492.9,-7.3) scale(6.7)" '
      'd="M6.62 10.79a15.05 15.05 0 0 0 6.59 6.59l2.2-2.2a1 1 0 0 1 1.02-.24c1.12.37 2.33.57 3.57.57a1 1 0 0 1 1 1V20'
      'a1 1 0 0 1-1 1A17 17 0 0 1 3 4a1 1 0 0 1 1-1h3.5a1 1 0 0 1 1 1c0 1.25.2 2.45.57 3.57a1 1 0 0 1-.25 1.02l-2.2 2.2z"/></svg>',
  'breadplay':
      '<svg viewBox="508 4 142 142"><path fill="#0DEFE1" stroke="#0DEFE1" stroke-width="24" stroke-linejoin="round" '
      'd="M528,22L528,128L630,75Z"/></svg>',
};

const _products = [
  (id: 'breadstream', name: 'BreadStream', url: ''),
  (id: 'breadcall', name: 'BreadCall', url: 'https://call.bmsolutions.vn/'),
  (id: 'breadplay', name: 'BreadPlay', url: 'https://play.bmsolutions.vn/'),
];

/// Product name that opens the switcher; the other products open in the browser.
class ProductMenu extends StatelessWidget {
  const ProductMenu({super.key});

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    tooltip: t('Switch product'),
    color: context.c.surface,
    position: PopupMenuPosition.under,
    onSelected: (url) {
      if (url.isNotEmpty) launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    },
    itemBuilder: (_) => [
      for (final p in _products)
        PopupMenuItem(
          value: p.url,
          child: Row(
            spacing: 10,
            children: [
              SvgPicture.string(_glyphs[p.id]!, width: 18, height: 18),
              Text(p.name, style: TextStyle(fontWeight: p.url.isEmpty ? FontWeight.w700 : FontWeight.w400)),
            ],
          ),
        ),
    ],
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        'BreadStream',
        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: context.c.text),
      ),
    ),
  );
}
