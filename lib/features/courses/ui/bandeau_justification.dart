import 'package:flutter/material.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/maboko_theme.dart';
import '../../../core/widgets/bandeau_alerte.dart';
import '../../messagerie/data/messagerie_repository.dart';
import '../../messagerie/ui/conversation_screen.dart';
import '../models/course.dart';

/// Rappel affiché tant que le chauffeur n'a pas justifié une modification
/// de son profil. Il n'est pas bloquant : les courses continuent.
class BandeauJustification extends StatelessWidget {
  const BandeauJustification({super.key, required this.justification, this.onRetour});

  final JustificationAttendue justification;

  /// Appelé au retour de la conversation, pour rafraîchir l'écran.
  final VoidCallback? onRetour;

  Future<void> _repondre(BuildContext context) async {
    try {
      final conversation = await const MessagerieRepository().support();
      if (!context.mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ConversationScreen(conversation: conversation)),
      );
      onRetour?.call();
    } on ApiException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: MabokoCouleurs.danger),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final champs = justification.champs;

    return BandeauAlerte(
      titre: 'Justification demandée',
      message: 'Vous avez modifié ${champs.isEmpty ? 'votre profil' : champs.join(', ').toLowerCase()}. '
          'L’équipe Maboko vous demande pourquoi : répondez-lui par message.',
      couleur: MabokoCouleurs.accent,
      icone: Icons.mark_chat_unread_outlined,
      libelleAction: 'Répondre à l’équipe',
      onAction: () => _repondre(context),
    );
  }
}
