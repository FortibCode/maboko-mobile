import 'package:flutter/material.dart';

import '../../../core/theme/maboko_theme.dart';
import '../models/course.dart';

/// Tableau de bord détaillé du chauffeur, sous les revenus du jour :
/// le mois en cours comparé au précédent, les indicateurs clés et les
/// dernières courses.
class ActiviteChauffeur extends StatelessWidget {
  const ActiviteChauffeur({super.key, required this.revenus, this.onVoirHistorique});

  final RevenusChauffeur revenus;
  final VoidCallback? onVoirHistorique;

  @override
  Widget build(BuildContext context) {
    final d = revenus.detail;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _carteMois(context, d),
        const SizedBox(height: 12),
        _grille(context, d),
        const SizedBox(height: 12),
        _annulations(context, d),
        const SizedBox(height: 12),
        _dernieresCourses(context, d),
      ],
    );
  }

  Widget _carteMois(BuildContext context, DetailActiviteChauffeur d) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [MabokoCouleurs.principale, MabokoCouleurs.secondaire],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Revenus ce mois-ci', style: TextStyle(color: Colors.white70, fontSize: 13)),
          const SizedBox(height: 6),
          Text(
            formaterFcfa(d.revenusMois),
            style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _pastille(_evolution(d.revenusMois, d.revenusMoisPrecedent)),
              _pastille(
                (
                  texte: '${d.coursesMois} course${d.coursesMois > 1 ? 's' : ''} '
                      '(${d.coursesMoisPrecedent} le mois dernier)',
                  icone: Icons.local_taxi_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Total depuis le début : ${formaterFcfa(revenus.total)} · ${revenus.nbCoursesTerminees} courses',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ],
      ),
    );
  }

  static ({String texte, IconData icone}) _evolution(double actuel, double precedent) {
    if (precedent <= 0) {
      return (
        texte: actuel > 0 ? 'Premier mois actif' : 'Pas encore de revenus ce mois',
        icone: Icons.trending_flat_rounded,
      );
    }
    final ecart = ((actuel - precedent) / precedent * 100).round();
    return (
      texte: '${ecart >= 0 ? '+' : ''}$ecart % vs mois dernier',
      icone: ecart >= 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded,
    );
  }

  Widget _pastille(({String texte, IconData icone}) p) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(p.icone, color: Colors.white, size: 15),
          const SizedBox(width: 4),
          Text(p.texte, style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _grille(BuildContext context, DetailActiviteChauffeur d) {
    final tuiles = [
      _Indicateur(
        Icons.star_rounded,
        Colors.amber.shade700,
        d.noteMoyenne > 0 ? d.noteMoyenne.toStringAsFixed(1) : '—',
        'Note moyenne',
      ),
      _Indicateur(
        Icons.task_alt_rounded,
        (d.tauxAcceptation ?? 0) >= 70 ? MabokoCouleurs.succes : MabokoCouleurs.accent,
        d.tauxAcceptation == null ? '—' : '${d.tauxAcceptation} %',
        'Acceptation',
      ),
      _Indicateur(Icons.payments_rounded, MabokoCouleurs.secondaire, formaterFcfa(d.prixMoyen), 'Prix moyen'),
      _Indicateur(Icons.date_range_rounded, MabokoCouleurs.principale, '${d.coursesSemaine}', 'Courses / 7 jours'),
      _Indicateur(Icons.route_rounded, Colors.blueGrey, '${_km(d.distanceMoisKm)} km', 'Distance ce mois'),
      _Indicateur(Icons.speed_rounded, Colors.teal, '${_km(d.distanceTotaleKm)} km', 'Distance totale'),
    ];

    return _bloc(
      context,
      titre: 'Mes indicateurs',
      enfant: GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 0.98,
        children: tuiles.map((t) => t.construire(context)).toList(),
      ),
    );
  }

  static String _km(double km) => km >= 100 ? km.round().toString() : km.toStringAsFixed(1);

  Widget _annulations(BuildContext context, DetailActiviteChauffeur d) {
    Widget ligne(String libelle, int valeur, Color couleur) => Expanded(
          child: Column(
            children: [
              Text('$valeur', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: couleur)),
              const SizedBox(height: 2),
              Text(
                libelle,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: context.texteSecondaireMaboko),
              ),
            ],
          ),
        );

    return _bloc(
      context,
      titre: 'Refus et annulations',
      enfant: Row(
        children: [
          ligne('Propositions refusées', d.refusees, MabokoCouleurs.accent),
          ligne('Annulées par moi', d.annuleesParMoi, MabokoCouleurs.danger),
          ligne('Annulées par le client', d.annuleesParClient, Colors.blueGrey),
        ],
      ),
    );
  }

  Widget _dernieresCourses(BuildContext context, DetailActiviteChauffeur d) {
    return _bloc(
      context,
      titre: 'Dernières courses',
      action: onVoirHistorique == null
          ? null
          : TextButton(
              onPressed: onVoirHistorique,
              child: const Text('Historique', style: TextStyle(color: MabokoCouleurs.secondaire)),
            ),
      enfant: d.dernieresCourses.isEmpty
          ? Text(
              'Vos courses terminées apparaîtront ici.',
              style: TextStyle(fontSize: 13, color: context.texteSecondaireMaboko),
            )
          : Column(
              children: d.dernieresCourses
                  .map(
                    (c) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: context.teinteMaboko,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.flag_rounded, size: 19, color: MabokoCouleurs.secondaire),
                      ),
                      title: Text(
                        '${c.depart} → ${c.arrivee}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                      ),
                      subtitle: Text(
                        [
                          if (c.termineeLe != null) _date(c.termineeLe!),
                          if (c.distanceKm != null) '${_km(c.distanceKm!)} km',
                        ].join(' · '),
                        style: TextStyle(fontSize: 12, color: context.texteSecondaireMaboko),
                      ),
                      trailing: Text(
                        formaterFcfa(c.prix),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                      ),
                    ),
                  )
                  .toList(),
            ),
    );
  }

  static String _date(DateTime date) {
    final local = date.toLocal();
    String deux(int n) => n.toString().padLeft(2, '0');
    return '${deux(local.day)}/${deux(local.month)} à ${deux(local.hour)}h${deux(local.minute)}';
  }

  Widget _bloc(BuildContext context, {required String titre, required Widget enfant, Widget? action}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: BoxDecoration(
        color: context.surfaceMaboko,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.bordureMaboko),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(titre, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              if (action != null) action,
            ],
          ),
          const SizedBox(height: 10),
          enfant,
        ],
      ),
    );
  }
}

class _Indicateur {
  const _Indicateur(this.icone, this.couleur, this.valeur, this.libelle);

  final IconData icone;
  final Color couleur;
  final String valeur;
  final String libelle;

  Widget construire(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      decoration: BoxDecoration(
        color: context.teinteMaboko,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icone, color: couleur, size: 20),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(valeur, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          ),
          const SizedBox(height: 2),
          Text(
            libelle,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: TextStyle(fontSize: 10.5, color: context.texteSecondaireMaboko, height: 1.15),
          ),
        ],
      ),
    );
  }
}
