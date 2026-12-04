import 'package:flutter/material.dart';

import '../theme/maboko_theme.dart';

/// Bandeau d'alerte en tête d'écran : profil refusé (avec le motif de
/// l'administrateur), justification attendue, etc.
class BandeauAlerte extends StatelessWidget {
  const BandeauAlerte({
    super.key,
    required this.titre,
    required this.message,
    this.couleur = MabokoCouleurs.danger,
    this.icone = Icons.error_outline_rounded,
    this.libelleAction,
    this.onAction,
  });

  /// Profil refusé : reprend le commentaire de l'administrateur.
  factory BandeauAlerte.refus({
    Key? key,
    required String? motif,
    String? libelleAction,
    VoidCallback? onAction,
  }) =>
      BandeauAlerte(
        key: key,
        titre: 'Votre profil a été refusé',
        message: motif?.trim().isNotEmpty == true
            ? 'Motif de l’administrateur : ${motif!.trim()}'
            : 'Contactez le support pour connaître le motif.',
        libelleAction: libelleAction,
        onAction: onAction,
      );

  final String titre;
  final String message;
  final Color couleur;
  final IconData icone;
  final String? libelleAction;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      decoration: BoxDecoration(
        color: couleur.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: couleur.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icone, color: couleur, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(titre, style: TextStyle(fontWeight: FontWeight.bold, color: couleur, fontSize: 14.5)),
                    const SizedBox(height: 3),
                    Text(
                      message,
                      style: TextStyle(fontSize: 13, height: 1.35, color: context.texteFortMaboko),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (libelleAction != null && onAction != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: onAction,
                style: TextButton.styleFrom(foregroundColor: couleur),
                child: Text(libelleAction!, style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
        ],
      ),
    );
  }
}
