import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/maboko_theme.dart';
import '../models/boutique.dart';

/// Fiche pratique d'une boutique sur son profil : ouvert ou fermé, adresse,
/// horaires de la semaine, livraison, et boutons Appeler / WhatsApp.
class FichePratiqueBoutique extends StatelessWidget {
  const FichePratiqueBoutique({super.key, required this.boutique});

  final Boutique boutique;

  static const _abreviations = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'];

  Future<void> _ouvrir(BuildContext context, Uri uri, String echec) async {
    final messager = ScaffoldMessenger.of(context);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      messager.showSnackBar(SnackBar(content: Text(echec), backgroundColor: MabokoCouleurs.danger));
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = boutique;
    final adresse = [b.adresse, b.localisation].where((m) => m != null && m.trim().isNotEmpty).join(' — ');
    final telephone = b.telephone?.trim();
    final whatsapp = (b.whatsapp?.trim().isNotEmpty == true ? b.whatsapp : b.telephone)?.trim();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.teinteMaboko,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.circle,
                size: 10,
                color: b.ouverteMaintenant ? MabokoCouleurs.succes : MabokoCouleurs.danger,
              ),
              const SizedBox(width: 6),
              Text(
                b.ouverteMaintenant ? 'Ouvert en ce moment' : 'Fermé en ce moment',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const Spacer(),
              if (b.livraison)
                const Row(
                  children: [
                    Icon(Icons.local_shipping_outlined, size: 16, color: MabokoCouleurs.accent),
                    SizedBox(width: 4),
                    Text('Livraison', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                  ],
                ),
            ],
          ),
          if (adresse.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.place_outlined, size: 18, color: MabokoCouleurs.secondaire),
                const SizedBox(width: 6),
                Expanded(child: Text(adresse, style: const TextStyle(fontSize: 13.5, height: 1.35))),
              ],
            ),
          ],
          if (b.horaires.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (var i = 0; i < joursSemaine.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Row(
                  children: [
                    SizedBox(
                      width: 42,
                      child: Text(_abreviations[i], style: TextStyle(color: context.texteSecondaireMaboko)),
                    ),
                    Text(
                      b.horaires[joursSemaine[i]] == null
                          ? 'Fermé'
                          : '${b.horaires[joursSemaine[i]]!.ouverture} – ${b.horaires[joursSemaine[i]]!.fermeture}',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ],
                ),
              ),
          ],
          if (telephone?.isNotEmpty == true || whatsapp?.isNotEmpty == true) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                if (telephone?.isNotEmpty == true)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _ouvrir(
                        context,
                        Uri(scheme: 'tel', path: telephone),
                        'Impossible de lancer l’appel.',
                      ),
                      icon: const Icon(Icons.call_outlined, size: 18),
                      label: const Text('Appeler'),
                    ),
                  ),
                if (telephone?.isNotEmpty == true && whatsapp?.isNotEmpty == true) const SizedBox(width: 8),
                if (whatsapp?.isNotEmpty == true)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _ouvrir(
                        context,
                        Uri.parse('https://wa.me/${whatsapp!.replaceAll(RegExp(r'[^0-9]'), '')}'),
                        'Impossible d’ouvrir WhatsApp.',
                      ),
                      icon: const Icon(Icons.chat_outlined, size: 18),
                      label: const Text('WhatsApp'),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
