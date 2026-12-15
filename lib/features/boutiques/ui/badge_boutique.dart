import 'package:flutter/material.dart';

import '../../../core/theme/maboko_theme.dart';

/// Petite étiquette « Boutique » à côté du nom, dans le fil et sur le profil.
class BadgeBoutique extends StatelessWidget {
  const BadgeBoutique({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: MabokoCouleurs.accent.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.storefront_rounded, size: 12, color: MabokoCouleurs.accent),
          SizedBox(width: 3),
          Text(
            'Boutique',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: MabokoCouleurs.accent),
          ),
        ],
      ),
    );
  }
}
