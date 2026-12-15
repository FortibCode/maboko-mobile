import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/maboko_theme.dart';
import '../../../core/widgets/etats.dart';
import '../../fil/models/publication.dart';
import '../../fil/ui/profil_public_screen.dart';
import '../data/boutique_repository.dart';
import '../models/boutique.dart';

/// Espace « Boutiques » de l'accueil : toutes les boutiques validées, visibles
/// de tous. Recherche par nom ou quartier, filtre par catégorie ; toucher une
/// boutique ouvre son profil (publications, fiche pratique, bouton Suivre).
class AnnuaireBoutiquesScreen extends StatefulWidget {
  const AnnuaireBoutiquesScreen({super.key});

  @override
  State<AnnuaireBoutiquesScreen> createState() => _AnnuaireBoutiquesScreenState();
}

class _AnnuaireBoutiquesScreenState extends State<AnnuaireBoutiquesScreen> {
  static const _depot = BoutiqueRepository();

  final _defilement = ScrollController();
  List<Boutique>? _boutiques;
  String? _erreur;
  String _recherche = '';
  String? _categorie;
  int _page = 1;
  bool _derniere = true;
  bool _suiteEnCours = false;
  Timer? _attente;

  @override
  void initState() {
    super.initState();
    _defilement.addListener(() {
      if (!_derniere && !_suiteEnCours && _defilement.position.extentAfter < 400) _chargerSuite();
    });
    _charger();
  }

  @override
  void dispose() {
    _attente?.cancel();
    _defilement.dispose();
    super.dispose();
  }

  Future<void> _charger() async {
    setState(() => _erreur = null);
    try {
      final page = await _depot.annuaire(recherche: _recherche, categorie: _categorie);
      if (!mounted) return;
      setState(() {
        _boutiques = page.boutiques;
        _page = 1;
        _derniere = page.derniere;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _erreur = e.message);
    }
  }

  Future<void> _chargerSuite() async {
    setState(() => _suiteEnCours = true);
    try {
      final page = await _depot.annuaire(recherche: _recherche, categorie: _categorie, page: _page + 1);
      if (!mounted) return;
      setState(() {
        _boutiques = [...?_boutiques, ...page.boutiques];
        _page++;
        _derniere = page.derniere;
      });
    } on ApiException {
      // La suite se rechargera au prochain défilement.
    } finally {
      if (mounted) setState(() => _suiteEnCours = false);
    }
  }

  void _rechercher(String texte) {
    _attente?.cancel();
    _attente = Timer(const Duration(milliseconds: 350), () {
      _recherche = texte;
      _charger();
    });
  }

  void _filtrer(String? categorie) {
    setState(() {
      _categorie = categorie;
      _boutiques = null;
    });
    _charger();
  }

  void _ouvrir(Boutique b) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProfilPublicScreen(
          auteur: AuteurPublication(
            id: b.utilisateurId,
            role: 'boutique',
            nomComplet: b.nom,
            avatarUrl: b.logoUrl,
            metier: b.categorie,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Boutiques & matériaux', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: context.texteFortMaboko,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              onChanged: _rechercher,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Nom, quartier, produit…',
                prefixIcon: const Icon(Icons.search_rounded),
                isDense: true,
                filled: true,
                fillColor: context.teinteMaboko,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
          ),
          SizedBox(
            height: 42,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _puce('Toutes', null),
                for (final c in categoriesBoutique) _puce(c, c),
              ],
            ),
          ),
          Expanded(child: _contenu()),
        ],
      ),
    );
  }

  Widget _puce(String libelle, String? valeur) {
    final choisie = _categorie == valeur;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(libelle),
        selected: choisie,
        onSelected: (_) => _filtrer(valeur),
        selectedColor: MabokoCouleurs.secondaire,
        labelStyle: TextStyle(
          color: choisie ? Colors.white : context.texteFortMaboko,
          fontWeight: FontWeight.w600,
        ),
        showCheckmark: false,
      ),
    );
  }

  Widget _contenu() {
    if (_erreur != null && _boutiques == null) return EtatErreur(message: _erreur!, onReessayer: _charger);
    final boutiques = _boutiques;
    if (boutiques == null) return const ChargementEnCours();

    if (boutiques.isEmpty) {
      return RefreshIndicator(
        color: MabokoCouleurs.secondaire,
        onRefresh: _charger,
        child: ListView(
          children: [
            const SizedBox(height: 40),
            EtatVide(
              icone: Icons.storefront_outlined,
              titre: 'Aucune boutique',
              message: _recherche.isNotEmpty || _categorie != null
                  ? 'Aucune boutique ne correspond à votre recherche.'
                  : 'Les boutiques des artisans apparaîtront ici dès leur validation.',
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: MabokoCouleurs.secondaire,
      onRefresh: _charger,
      child: ListView.builder(
        controller: _defilement,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: boutiques.length + (_suiteEnCours ? 1 : 0),
        itemBuilder: (_, i) => i >= boutiques.length
            ? const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              )
            : _carte(boutiques[i]),
      ),
    );
  }

  Widget _carte(Boutique b) {
    final logo = b.logoUrl;
    final details = [
      if (b.categorie != null) b.categorie!,
      if (b.localisation != null) b.localisation!,
    ].join(' · ');

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      color: Theme.of(context).cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: context.bordureMaboko),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _ouvrir(b),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: context.teinteMaboko,
                backgroundImage: logo?.isNotEmpty == true ? NetworkImage(logo!) : null,
                child: logo?.isNotEmpty == true
                    ? null
                    : const Icon(Icons.storefront_rounded, color: MabokoCouleurs.secondaire),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      b.nom,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15.5),
                    ),
                    if (details.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(details, style: TextStyle(fontSize: 12.5, color: context.texteSecondaireMaboko)),
                    ],
                    if (b.description?.isNotEmpty == true) ...[
                      const SizedBox(height: 6),
                      Text(
                        b.description!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, height: 1.35),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _etiquette(
                          b.ouverteMaintenant ? 'Ouvert' : 'Fermé',
                          b.ouverteMaintenant ? MabokoCouleurs.succes : MabokoCouleurs.danger,
                        ),
                        if (b.livraison) _etiquette('Livraison', MabokoCouleurs.accent),
                        _etiquette('${b.abonnes} abonné${b.abonnes > 1 ? 's' : ''}', MabokoCouleurs.secondaire),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _etiquette(String texte, Color couleur) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: couleur.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(texte, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: couleur)),
      );
}
