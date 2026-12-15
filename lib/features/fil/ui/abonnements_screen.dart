import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/maboko_theme.dart';
import '../../../core/widgets/etats.dart';
import '../data/fil_repository.dart';
import '../models/publication.dart';
import 'profil_public_screen.dart';

/// Demande confirmation avant de se désabonner, comme sur Instagram.
/// Renvoie vrai si le membre confirme.
Future<bool> confirmerDesabonnement(
  BuildContext context, {
  required String nom,
  String? avatarUrl,
}) async {
  final confirme = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    builder: (contexte) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 34,
              backgroundColor: contexte.teinteMaboko,
              backgroundImage: avatarUrl?.isNotEmpty == true ? NetworkImage(avatarUrl!) : null,
              child: avatarUrl?.isNotEmpty == true
                  ? null
                  : const Icon(Icons.person, size: 32, color: MabokoCouleurs.secondaire),
            ),
            const SizedBox(height: 12),
            Text(
              'Se désabonner de $nom ?',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 6),
            Text(
              'Ses publications et ses stories ne seront plus mises en avant dans votre fil.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: contexte.texteSecondaireMaboko),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.pop(contexte, true),
                style: FilledButton.styleFrom(
                  backgroundColor: MabokoCouleurs.danger,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(44),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text('Se désabonner', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: () => Navigator.pop(contexte, false),
                child: const Text('Annuler'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  return confirme ?? false;
}

/// Abonnés et abonnements d'un profil, en deux onglets comme sur Instagram.
///
/// Chaque ligne ouvre le profil du membre et porte un bouton Suivre /
/// Abonné(e) quand le compte peut être suivi (artisans et boutiques).
class AbonnementsScreen extends StatefulWidget {
  const AbonnementsScreen({
    super.key,
    required this.utilisateurId,
    required this.nom,
    this.ongletAbonnements = false,
    this.estMoi = false,
  });

  final int utilisateurId;
  final String nom;

  /// Ouvre directement l'onglet « Abonnements » plutôt que « Abonnés ».
  final bool ongletAbonnements;
  final bool estMoi;

  @override
  State<AbonnementsScreen> createState() => _AbonnementsScreenState();
}

class _AbonnementsScreenState extends State<AbonnementsScreen> {
  /// Vrai dès qu'un abonnement a changé : l'écran appelant recharge ses compteurs.
  bool _modifie = false;

  @override
  Widget build(BuildContext context) {
    return PopScope<bool>(
      canPop: false,
      onPopInvokedWithResult: (aQuitte, _) {
        if (!aQuitte) Navigator.pop(context, _modifie);
      },
      child: DefaultTabController(
        length: 2,
        initialIndex: widget.ongletAbonnements ? 1 : 0,
        child: Scaffold(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          appBar: AppBar(
            title: Text(widget.nom, style: const TextStyle(fontWeight: FontWeight.bold)),
            backgroundColor: Theme.of(context).scaffoldBackgroundColor,
            foregroundColor: context.texteFortMaboko,
            elevation: 0,
            scrolledUnderElevation: 0,
            bottom: TabBar(
              labelColor: context.texteFortMaboko,
              unselectedLabelColor: context.texteSecondaireMaboko,
              indicatorColor: MabokoCouleurs.secondaire,
              labelStyle: const TextStyle(fontWeight: FontWeight.bold),
              tabs: const [Tab(text: 'Abonnés'), Tab(text: 'Abonnements')],
            ),
          ),
          body: TabBarView(
            children: [
              _ListeMembres(
                utilisateurId: widget.utilisateurId,
                abonnes: true,
                estMoi: widget.estMoi,
                onModifie: () => _modifie = true,
              ),
              _ListeMembres(
                utilisateurId: widget.utilisateurId,
                abonnes: false,
                estMoi: widget.estMoi,
                onModifie: () => _modifie = true,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ListeMembres extends StatefulWidget {
  const _ListeMembres({
    required this.utilisateurId,
    required this.abonnes,
    required this.estMoi,
    required this.onModifie,
  });

  final int utilisateurId;
  final bool abonnes;
  final bool estMoi;
  final VoidCallback onModifie;

  @override
  State<_ListeMembres> createState() => _ListeMembresState();
}

class _ListeMembresState extends State<_ListeMembres> with AutomaticKeepAliveClientMixin {
  static const _fil = FilRepository();

  final _defilement = ScrollController();
  final _enCours = <int>{};
  List<MembreSuivi>? _membres;
  String? _erreur;
  String _recherche = '';
  int _page = 1;
  bool _derniere = true;
  bool _chargementSuite = false;
  Timer? _attenteRecherche;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _defilement.addListener(_auBasDeLaListe);
    _charger();
  }

  @override
  void dispose() {
    _attenteRecherche?.cancel();
    _defilement.dispose();
    super.dispose();
  }

  Future<void> _charger() async {
    setState(() => _erreur = null);
    try {
      final page = await _fil.membresSuivis(
        widget.utilisateurId,
        abonnes: widget.abonnes,
        recherche: _recherche,
      );
      if (!mounted) return;
      setState(() {
        _membres = page.membres;
        _page = 1;
        _derniere = page.derniere;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _erreur = e.message);
    }
  }

  void _auBasDeLaListe() {
    if (_derniere || _chargementSuite) return;
    if (_defilement.position.extentAfter < 300) _chargerSuite();
  }

  Future<void> _chargerSuite() async {
    setState(() => _chargementSuite = true);
    try {
      final page = await _fil.membresSuivis(
        widget.utilisateurId,
        abonnes: widget.abonnes,
        page: _page + 1,
        recherche: _recherche,
      );
      if (!mounted) return;
      setState(() {
        _membres = [...?_membres, ...page.membres];
        _page++;
        _derniere = page.derniere;
      });
    } on ApiException catch (e) {
      _informer(e.message);
    } finally {
      if (mounted) setState(() => _chargementSuite = false);
    }
  }

  void _rechercher(String texte) {
    _attenteRecherche?.cancel();
    _attenteRecherche = Timer(const Duration(milliseconds: 350), () {
      _recherche = texte;
      _charger();
    });
  }

  Future<void> _basculer(MembreSuivi membre) async {
    if (_enCours.contains(membre.id)) return;

    final avant = membre.estAbonne;
    if (avant &&
        !await confirmerDesabonnement(context, nom: membre.nomComplet, avatarUrl: membre.avatarUrl)) {
      return;
    }

    setState(() {
      _enCours.add(membre.id);
      membre.estAbonne = !avant;
    });

    try {
      final abonne = await _fil.basculerSuivi(membre.id);
      widget.onModifie();
      if (!mounted) return;
      setState(() => membre.estAbonne = abonne);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => membre.estAbonne = avant);
      _informer(e.message);
    } finally {
      if (mounted) setState(() => _enCours.remove(membre.id));
    }
  }

  Future<void> _ouvrirProfil(MembreSuivi membre) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProfilPublicScreen(auteur: membre.commeAuteur, estMonProfil: membre.estMoi),
      ),
    );
  }

  void _informer(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: MabokoCouleurs.danger),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: TextField(
            onChanged: _rechercher,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Rechercher',
              prefixIcon: const Icon(Icons.search_rounded),
              isDense: true,
              filled: true,
              fillColor: context.teinteMaboko,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        Expanded(child: _contenu()),
      ],
    );
  }

  Widget _contenu() {
    if (_erreur != null && _membres == null) {
      return EtatErreur(message: _erreur!, onReessayer: _charger);
    }
    final membres = _membres;
    if (membres == null) return const ChargementEnCours();

    if (membres.isEmpty) {
      return RefreshIndicator(
        color: MabokoCouleurs.secondaire,
        onRefresh: _charger,
        child: ListView(
          children: [
            const SizedBox(height: 40),
            EtatVide(
              icone: widget.abonnes ? Icons.people_outline_rounded : Icons.person_add_alt_outlined,
              titre: _recherche.isNotEmpty
                  ? 'Aucun résultat'
                  : (widget.abonnes ? 'Aucun abonné' : 'Aucun abonnement'),
              message: _recherche.isNotEmpty
                  ? null
                  : widget.abonnes
                      ? (widget.estMoi
                          ? 'Les personnes qui vous suivent apparaîtront ici.'
                          : 'Personne ne suit encore ce compte.')
                      : (widget.estMoi
                          ? 'Suivez des artisans et des boutiques pour voir leurs publications en premier.'
                          : 'Ce membre ne suit encore aucun compte.'),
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
        padding: const EdgeInsets.only(bottom: 24),
        itemCount: membres.length + (_chargementSuite ? 1 : 0),
        itemBuilder: (_, i) {
          if (i >= membres.length) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            );
          }
          return _ligne(membres[i]);
        },
      ),
    );
  }

  Widget _ligne(MembreSuivi membre) {
    final avatar = membre.avatarUrl;
    final sousTitre = membre.metier?.isNotEmpty == true ? membre.metier! : _libelleRole(membre.role);

    return ListTile(
      onTap: () => _ouvrirProfil(membre),
      leading: CircleAvatar(
        radius: 24,
        backgroundColor: context.teinteMaboko,
        backgroundImage: avatar?.isNotEmpty == true ? NetworkImage(avatar!) : null,
        child: avatar?.isNotEmpty == true
            ? null
            : const Icon(Icons.person, color: MabokoCouleurs.secondaire),
      ),
      title: Text(
        membre.nomComplet,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5),
      ),
      subtitle: Text(
        sousTitre,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 12.5, color: context.texteSecondaireMaboko),
      ),
      trailing: membre.peutEtreSuivi && !membre.estMoi ? _boutonSuivre(membre) : null,
    );
  }

  Widget _boutonSuivre(MembreSuivi membre) {
    final abonne = membre.estAbonne;
    final forme = RoundedRectangleBorder(borderRadius: BorderRadius.circular(8));
    const taille = Size(104, 34);
    final occupe = _enCours.contains(membre.id);
    final libelle = Text(
      abonne ? 'Abonné(e)' : 'Suivre',
      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
    );

    return abonne
        ? FilledButton.tonal(
            onPressed: occupe ? null : () => _basculer(membre),
            style: FilledButton.styleFrom(
              backgroundColor: context.teinteMaboko,
              foregroundColor: context.texteFortMaboko,
              minimumSize: taille,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              shape: forme,
            ),
            child: libelle,
          )
        : FilledButton(
            onPressed: occupe ? null : () => _basculer(membre),
            style: FilledButton.styleFrom(
              backgroundColor: MabokoCouleurs.secondaire,
              foregroundColor: Colors.white,
              minimumSize: taille,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              shape: forme,
            ),
            child: libelle,
          );
  }

  static String _libelleRole(String? role) => switch (role) {
        'artisan' => 'Artisan',
        'boutique' => 'Boutique',
        'chauffeur' => 'Chauffeur',
        _ => 'Client',
      };
}
