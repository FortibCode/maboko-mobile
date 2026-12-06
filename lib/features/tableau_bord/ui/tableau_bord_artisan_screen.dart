import 'package:flutter/material.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/maboko_theme.dart';
import '../../../core/widgets/bandeau_alerte.dart';
import '../../../core/widgets/etats.dart';
import '../../artisans/ui/fiche_artisan_screen.dart';
import '../../artisans/models/artisan.dart';
import '../../artisans/ui/avis_recus_screen.dart';
import '../../artisans/ui/mes_stories_screen.dart';
import '../../demandes/models/demande.dart';
import '../../demandes/ui/demande_detail_screen.dart';
import '../../demandes/ui/demandes_screen.dart';
import '../../publicite/ui/booster_profil_screen.dart';
import '../data/tableau_bord_repository.dart';
import '../models/tableau_bord.dart';
import 'graphique_revenus.dart';

/// Tableau de bord artisan enrichi (§5.2.1) : missions, revenus, réputation,
/// avis reçus et badges.
class TableauBordArtisanScreen extends StatefulWidget {
  const TableauBordArtisanScreen({super.key, this.enTete});

  final Widget? enTete;

  @override
  State<TableauBordArtisanScreen> createState() => _TableauBordArtisanScreenState();
}

class _TableauBordArtisanScreenState extends State<TableauBordArtisanScreen> {
  static const _repository = TableauBordRepository();

  TableauBord? _bord;
  bool _chargement = true;
  String? _erreur;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    setState(() {
      _chargement = true;
      _erreur = null;
    });

    try {
      final bord = await _repository.charger();
      if (!mounted) return;
      setState(() {
        _bord = bord;
        _chargement = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _erreur = e.message;
        _chargement = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.enTete != null) {
      return Container(
        color: context.fondMaboko,
        child: Column(
          children: [
            widget.enTete!,
            Expanded(child: _corps()),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: context.fondMaboko,
      appBar: AppBar(
        title: const Text('Mon activité'),
        backgroundColor: MabokoCouleurs.secondaire,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: _corps(),
    );
  }

  Widget _corps() {
    if (_chargement) return const ChargementEnCours();

    if (_erreur != null) return EtatErreur(message: _erreur!, onReessayer: _charger);

    final bord = _bord!;

    if (bord.ficheManquante) {
      return EtatVide(
        icone: Icons.badge_outlined,
        titre: 'Votre fiche artisan est incomplète',
        message: 'Renseignez votre métier et votre zone d’intervention pour '
            'apparaître dans les recherches et recevoir des missions.',
        action: FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: MabokoCouleurs.secondaire,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          ),
          onPressed: () async {
            final cree = await Navigator.push<bool>(
              context,
              MaterialPageRoute(builder: (_) => const FicheArtisanScreen()),
            );
            if (cree == true) await _charger();
          },
          icon: const Icon(Icons.edit_outlined, size: 19),
          label: const Text('Compléter ma fiche',
              style: TextStyle(fontWeight: FontWeight.bold)),
        ),
      );
    }

    return RefreshIndicator(
      color: MabokoCouleurs.secondaire,
      onRefresh: _charger,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          if (bord.estRefuse) ...[
            BandeauAlerte.refus(
              motif: bord.motifRefus,
              libelleAction: 'Corriger ma fiche',
              onAction: () async {
                await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(builder: (_) => const FicheArtisanScreen(modification: true)),
                );
                await _charger();
              },
            ),
            const SizedBox(height: 12),
          ],
          // 👇 BLOC REVENUS & PERFORMANCE 👇
          _carteRevenus(bord),
          const SizedBox(height: 12),
          _banniereBooster(),
          const SizedBox(height: 16),

          // 👇 BLOC COMPTEURS MISSIONS 👇
          _compteursMissions(bord),
          const SizedBox(height: 16),

          // 👇 BLOC PERFORMANCE 👇
          _blocPerformance(bord),
          const SizedBox(height: 16),

          // 👇 BLOC AVIS & RÉPUTATION 👇
          _blocAvis(bord),
          const SizedBox(height: 16),

          // 👇 BLOC VISIBILITÉ SUR LE FIL 👇
          _blocVisibilite(bord),
          const SizedBox(height: 16),

          // 👇 BLOC GRAPHIQUE REVENUS 👇
          _bloc(
            titre: 'Revenus des 12 derniers mois',
            enfant: GraphiqueRevenus(serie: bord.revenusParMois),
          ),
          const SizedBox(height: 16),

          // 👇 BLOC BADGES 👇
          if (bord.badges.isNotEmpty) ...[
            _bloc(
              titre: 'Mes badges',
              enfant: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: bord.badges
                    .map<Widget>((b) => Container(
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                          decoration: BoxDecoration(
                            color: context.teinteMaboko,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: MabokoCouleurs.accent.withValues(alpha: 0.55)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.workspace_premium_rounded,
                                  size: 15, color: MabokoCouleurs.accent),
                              const SizedBox(width: 6),
                              Text(
                                b.nom,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: context.texteFortMaboko,
                                ),
                              ),
                            ],
                          ),
                        ))
                    .toList(),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // 👇 BLOC DEMANDES À TRAITER 👇
          _demandesATraiter(bord),
        ],
      ),
    );
  }

  Widget _carteRevenus(TableauBord bord) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [MabokoCouleurs.accent, MabokoCouleurs.secondaire],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Revenus générés',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'maboko ${bord.plan ?? 'Gratuit'}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            formaterFcfa(bord.revenusTotal),
            style: const TextStyle(color: Colors.white, fontSize: 27, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          Text(
            'Dont ${formaterFcfa(bord.revenusMois)} ce mois-ci',
            style: const TextStyle(color: Colors.white70, fontSize: 12.5),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _pastilleEvolution(bord.revenusMois, bord.performance.revenusMoisPrecedent),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Panier moyen : ${formaterFcfa(bord.performance.panierMoyen)}',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Évolution par rapport au mois précédent, sur la carte des revenus.
  Widget _pastilleEvolution(double actuel, double precedent) {
    final String texte;
    final IconData icone;
    if (precedent <= 0) {
      texte = actuel > 0 ? 'Nouveau ce mois' : 'Pas encore de revenus';
      icone = Icons.trending_flat_rounded;
    } else {
      final ecart = ((actuel - precedent) / precedent * 100).round();
      texte = '${ecart >= 0 ? '+' : ''}$ecart % vs mois dernier';
      icone = ecart >= 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icone, color: Colors.white, size: 15),
          const SizedBox(width: 4),
          Text(texte, style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _blocPerformance(TableauBord bord) {
    final perf = bord.performance;
    final taux = perf.tauxAcceptation;

    return _bloc(
      titre: 'Performance',
      enfant: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Taux d’acceptation', style: TextStyle(fontSize: 13, color: context.texteSecondaireMaboko)),
              const Spacer(),
              Text(
                taux == null ? '—' : '$taux %',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              minHeight: 8,
              value: (taux ?? 0) / 100,
              backgroundColor: context.teinteMaboko,
              valueColor: AlwaysStoppedAnimation(
                (taux ?? 0) >= 70 ? MabokoCouleurs.succes : MabokoCouleurs.accent,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 2,
                child: _mini(
                  '${perf.termineesMois}',
                  'Terminées ce mois',
                  sousTexte: 'contre ${perf.termineesMoisPrecedent} le mois dernier',
                ),
              ),
              Expanded(child: _mini('${perf.refusees}', 'Refusées')),
              Expanded(child: _mini('${perf.annulees}', 'Annulées')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _mini(String valeur, String libelle, {String? sousTexte}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(valeur, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        Text(libelle, style: TextStyle(fontSize: 11.5, color: context.texteSecondaireMaboko)),
        if (sousTexte != null)
          Text(sousTexte, style: TextStyle(fontSize: 10.5, color: context.texteSecondaireMaboko)),
      ],
    );
  }

  Widget _blocVisibilite(TableauBord bord) {
    final v = bord.visibilite;

    Future<void> ouvrirStories() async {
      await Navigator.push(context, MaterialPageRoute(builder: (_) => const MesStoriesScreen()));
      await _charger();
    }

    Widget tuile(IconData icone, Color couleur, int valeur, String libelle, {VoidCallback? onTap}) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          decoration: BoxDecoration(
            color: context.teinteMaboko,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icone, color: couleur, size: 20),
              const SizedBox(height: 6),
              Text('$valeur', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              Text(
                libelle,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, color: context.texteSecondaireMaboko),
              ),
            ],
          ),
        ),
      );
    }

    return _bloc(
      titre: 'Visibilité sur le fil',
      enfant: GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 1.05,
        children: [
          tuile(Icons.people_alt_rounded, MabokoCouleurs.secondaire, v.abonnes, 'Abonnés'),
          tuile(Icons.grid_on_rounded, MabokoCouleurs.principale, v.publications, 'Publications'),
          tuile(Icons.favorite_rounded, Colors.red, v.likesRecus, 'J’aime reçus'),
          tuile(Icons.chat_bubble_rounded, MabokoCouleurs.accent, v.commentairesRecus, 'Commentaires'),
          tuile(Icons.auto_stories_rounded, MabokoCouleurs.succes, v.storiesActives, 'Stories en ligne',
              onTap: ouvrirStories),
          tuile(Icons.remove_red_eye_rounded, Colors.blueGrey, v.vuesStories, 'Vues stories',
              onTap: ouvrirStories),
        ],
      ),
    );
  }

  // 👇 NOUVEAU WIDGET : Bloc Avis et Réputation 👇
  Widget _blocAvis(TableauBord bord) {
    return _bloc(
      titre: 'Avis et Réputation',
      action: TextButton(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AvisRecusScreen()),
          );
        },
        child: const Text('Voir tout', style: TextStyle(color: MabokoCouleurs.secondaire)),
      ),
      enfant: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Etoiles(note: bord.noteMoyenne, taille: 22),
              const SizedBox(width: 10),
              Text(
                bord.nbAvis == 0 ? 'Aucun avis' : bord.noteMoyenne.toStringAsFixed(1),
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(width: 6),
              if (bord.nbAvis > 0)
                Text(
                  'sur ${bord.nbAvis} avis',
                  style: TextStyle(fontSize: 13, color: context.texteSecondaireMaboko),
                ),
            ],
          ),
          if (bord.nbAvis > 0) ...[
            const SizedBox(height: 12),
            for (var note = 5; note >= 1; note--) _barreNote(note, bord),
          ],
          if (bord.derniersAvis.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Divider(height: 1),
            ...bord.derniersAvis.map(_ligneAvis),
          ],
        ],
      ),
    );
  }

  Widget _barreNote(int note, TableauBord bord) {
    final total = bord.repartitionNotes.values.fold<int>(0, (a, b) => a + b);
    final nombre = bord.repartitionNotes[note] ?? 0;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(width: 14, child: Text('$note', style: const TextStyle(fontSize: 12))),
          const Icon(Icons.star_rounded, size: 14, color: Colors.amber),
          const SizedBox(width: 6),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                minHeight: 6,
                value: total == 0 ? 0 : nombre / total,
                backgroundColor: context.teinteMaboko,
                valueColor: const AlwaysStoppedAnimation(Colors.amber),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 24,
            child: Text('$nombre', textAlign: TextAlign.end, style: const TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _ligneAvis(Avis avis) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  avis.auteur ?? 'Client Maboko',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                ),
              ),
              Etoiles(note: avis.note.toDouble(), taille: 14),
            ],
          ),
          if (avis.commentaire?.isNotEmpty == true) ...[
            const SizedBox(height: 3),
            Text(
              avis.commentaire!,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, color: context.texteSecondaireMaboko, height: 1.35),
            ),
          ],
        ],
      ),
    );
  }

  Widget _compteursMissions(TableauBord bord) {
    return Row(
      children: [
        Expanded(child: _tuile('${bord.compteurs.enAttente}', 'À traiter', MabokoCouleurs.accent)),
        const SizedBox(width: 10),
        Expanded(child: _tuile('${bord.compteurs.enCours}', 'En cours', MabokoCouleurs.secondaire)),
        const SizedBox(width: 10),
        Expanded(child: _tuile('${bord.compteurs.terminees}', 'Terminées', MabokoCouleurs.succes)),
      ],
    );
  }

  Widget _tuile(String valeur, String libelle, Color couleur) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      decoration: BoxDecoration(
        color: context.surfaceMaboko,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.bordureMaboko),
      ),
      child: Column(
        children: [
          Text(
            valeur,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: couleur),
          ),
          const SizedBox(height: 3),
          Text(
            libelle,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.5, color: context.texteSecondaireMaboko),
          ),
        ],
      ),
    );
  }

  Widget _demandesATraiter(TableauBord bord) {
    return _bloc(
      titre: 'Demandes à traiter',
      action: TextButton(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const DemandesScreen(estArtisan: true)),
        ),
        child: const Text('Tout voir', style: TextStyle(color: MabokoCouleurs.secondaire)),
      ),
      enfant: bord.dernieresDemandes.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Aucune nouvelle demande. Les missions qui vous sont adressées apparaîtront ici.',
                style: TextStyle(color: context.texteSecondaireMaboko, fontSize: 13.5, height: 1.4),
              ),
            )
          : Column(children: bord.dernieresDemandes.map<Widget>(_ligneDemande).toList()),
    );
  }

  Widget _ligneDemande(Demande demande) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: context.teinteMaboko,
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Icon(Icons.assignment_outlined, size: 20, color: MabokoCouleurs.secondaire),
      ),
      title: Text(
        demande.titre,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        '${demande.clientNom ?? 'Client'} · ${formaterFcfa(demande.budgetEstime)}',
        style: TextStyle(fontSize: 12, color: context.texteSecondaireMaboko),
      ),
      trailing: Icon(Icons.arrow_forward_ios, size: 14, color: context.texteSecondaireMaboko),
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => DemandeDetailScreen(demandeId: demande.id, estArtisan: true),
          ),
        );
        await _charger();
      },
    );
  }

  Widget _bloc({required String titre, required Widget enfant, Widget? action}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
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

  Widget _banniereBooster() {
    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const BoosterProfilScreen()),
        );
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.amber.shade50.withValues(alpha: 0.8),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.amber.shade300),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.amber.shade400,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.rocket_launch_rounded, color: Colors.white, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Booster mon profil & mes missions',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14.5,
                      color: Colors.brown.shade900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Passez en tête des recherches et affichez votre pub',
                    style: TextStyle(fontSize: 12, color: Colors.brown.shade700),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded, size: 16, color: Colors.brown.shade800),
          ],
        ),
      ),
    );
  }
}