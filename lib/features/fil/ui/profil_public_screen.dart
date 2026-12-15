import 'package:flutter/material.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/maboko_theme.dart';
import '../../../core/widgets/etats.dart';
import '../../boutiques/ui/badge_boutique.dart';
import '../../boutiques/ui/fiche_pratique_boutique.dart';
import '../../messagerie/data/messagerie_repository.dart';
import '../../messagerie/ui/conversation_screen.dart';
import '../data/fil_repository.dart';
import '../models/publication.dart';
import 'abonnements_screen.dart';
import 'lecteur_stories_screen.dart';
import 'publication_detail_screen.dart';

/// Profil public d'un membre, comme sur Instagram : ce qu'on voit en touchant
/// son nom dans le fil ou dans une story.
///
/// Photo, nom, métier, bio, compteurs (publications, abonnés, abonnements),
/// boutons « Suivre » et « Message », puis ses publications en grille, en
/// deux onglets : Photos et Vidéos. Aucune information personnelle (ni
/// téléphone, ni email, ni adresse) ni bouton de gestion du compte.
class ProfilPublicScreen extends StatefulWidget {
  const ProfilPublicScreen({
    super.key,
    required this.auteur,
    this.estMonProfil = false,
  });

  /// Ce que l'écran appelant connaît déjà de l'auteur : affiché tout de
  /// suite, le temps que le profil complet arrive.
  final AuteurPublication auteur;
  final bool estMonProfil;

  @override
  State<ProfilPublicScreen> createState() => _ProfilPublicScreenState();
}

class _ProfilPublicScreenState extends State<ProfilPublicScreen> {
  static const _fil = FilRepository();
  static const _messagerie = MessagerieRepository();

  ProfilPublic? _profil;
  List<Publication>? _photos;
  List<Publication>? _videos;
  String? _erreur;
  bool _suiviEnCours = false;
  bool _ouvertureChat = false;

  bool get _estMoi => widget.estMonProfil || (_profil?.estMoi ?? false);

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    setState(() => _erreur = null);
    final id = widget.auteur.id;

    try {
      final resultats = await Future.wait<Object?>([
        id > 0 ? _fil.profilPublic(id) : Future.value(null),
        _fil.publications(artisanId: id, type: 'photos'),
        _fil.publications(artisanId: id, type: 'videos'),
      ]);
      if (!mounted) return;
      setState(() {
        _profil = resultats[0] as ProfilPublic?;
        _photos = resultats[1] as List<Publication>;
        _videos = resultats[2] as List<Publication>;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _erreur = e.message);
    }
  }

  Future<void> _basculerSuivi() async {
    final profil = _profil;
    if (profil == null || _suiviEnCours) return;

    final avant = profil.estAbonne;
    if (avant &&
        !await confirmerDesabonnement(context, nom: profil.nomComplet, avatarUrl: profil.avatarUrl)) {
      return;
    }
    if (!mounted) return;

    setState(() {
      _suiviEnCours = true;
      profil.estAbonne = !avant;
      profil.abonnes += avant ? -1 : 1;
    });

    try {
      final abonne = await _fil.basculerSuivi(profil.id);
      if (!mounted) return;
      setState(() {
        if (abonne != profil.estAbonne) profil.abonnes += abonne ? 1 : -1;
        profil.estAbonne = abonne;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        profil.estAbonne = avant;
        profil.abonnes += avant ? 1 : -1;
      });
      _informer(e.message);
    } finally {
      if (mounted) setState(() => _suiviEnCours = false);
    }
  }

  Future<void> _contacter() async {
    if (_ouvertureChat || widget.auteur.id <= 0) return;
    setState(() => _ouvertureChat = true);

    try {
      final conversation = await _messagerie.ouvrir(interlocuteurId: widget.auteur.id);
      if (!mounted) return;
      setState(() => _ouvertureChat = false);
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ConversationScreen(conversation: conversation)),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _ouvertureChat = false);
      _informer(e.message);
    }
  }

  /// Toucher « abonnés » ou « abonnements » ouvre les listes, comme sur Instagram.
  Future<void> _ouvrirAbonnements({required bool abonnements}) async {
    final profil = _profil;
    if (profil == null) return;

    final modifie = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AbonnementsScreen(
          utilisateurId: profil.id,
          nom: profil.matricule ?? profil.nomComplet,
          ongletAbonnements: abonnements,
          estMoi: _estMoi,
        ),
      ),
    );
    if (modifie == true && mounted) await _charger();
  }

  /// Toucher la photo d'un membre qui a une story en ligne l'ouvre.
  Future<void> _ouvrirStories() async {
    try {
      final stories = (await _fil.stories()).where((s) => s.auteur.id == widget.auteur.id).toList();
      if (!mounted || stories.isEmpty) return;
      await LecteurStoriesScreen.ouvrir(
        context,
        groupes: GroupeStories.regrouper(stories),
        monId: _estMoi ? widget.auteur.id : null,
      );
    } on ApiException catch (e) {
      _informer(e.message);
    }
  }

  Future<void> _ouvrirPublication(Publication publication) async {
    final supprimee = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => PublicationDetailScreen(publication: publication, estMaPublication: _estMoi),
      ),
    );
    if (supprimee == true && mounted) await _charger();
  }

  void _informer(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: MabokoCouleurs.danger),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profil = _profil;
    final titre = widget.estMonProfil
        ? 'Mes publications'
        : (profil?.matricule ?? profil?.nomComplet ?? widget.auteur.nomComplet);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          title: Text(titre, style: const TextStyle(fontWeight: FontWeight.bold)),
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          foregroundColor: context.texteFortMaboko,
          elevation: 0,
          scrolledUnderElevation: 0,
        ),
        body: _erreur != null && _photos == null
            ? EtatErreur(message: _erreur!, onReessayer: _charger)
            : RefreshIndicator(
                color: MabokoCouleurs.secondaire,
                onRefresh: _charger,
                child: NestedScrollView(
                  headerSliverBuilder: (_, __) => [
                    SliverToBoxAdapter(child: _entete()),
                    const SliverPersistentHeader(pinned: true, delegate: _BarreOnglets()),
                  ],
                  body: TabBarView(
                    children: [
                      _grille(_photos, video: false),
                      _grille(_videos, video: true),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _entete() {
    final profil = _profil;
    final nom = profil?.nomComplet ?? widget.auteur.nomComplet;
    final avatar = profil?.avatarUrl ?? widget.auteur.avatarUrl;
    final metier = profil?.metier ?? widget.auteur.metier;
    final story = profil?.storyEnLigne ?? false;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: story ? _ouvrirStories : null,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: story
                        ? const LinearGradient(
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                            colors: [MabokoCouleurs.accent, MabokoCouleurs.secondaire],
                          )
                        : null,
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: Theme.of(context).scaffoldBackgroundColor,
                      shape: BoxShape.circle,
                    ),
                    child: CircleAvatar(
                      radius: 40,
                      backgroundColor: context.teinteMaboko,
                      backgroundImage: avatar?.isNotEmpty == true ? NetworkImage(avatar!) : null,
                      child: avatar?.isNotEmpty == true
                          ? null
                          : const Icon(Icons.person, size: 38, color: MabokoCouleurs.secondaire),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _compteur(profil?.publications ?? ((_photos?.length ?? 0) + (_videos?.length ?? 0)), 'publications'),
                    _compteur(profil?.abonnes, 'abonnés',
                        onTap: () => _ouvrirAbonnements(abonnements: false)),
                    _compteur(profil?.abonnements, 'abonnements',
                        onTap: () => _ouvrirAbonnements(abonnements: true)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Flexible(child: Text(nom, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15.5))),
              if (profil?.boutique != null || widget.auteur.estBoutique) ...[
                const SizedBox(width: 6),
                const BadgeBoutique(),
              ],
            ],
          ),
          if (metier != null && metier.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              metier,
              style: const TextStyle(color: MabokoCouleurs.secondaire, fontWeight: FontWeight.w600, fontSize: 13.5),
            ),
          ],
          if (profil?.bio?.isNotEmpty == true) ...[
            const SizedBox(height: 6),
            Text(profil!.bio!, style: const TextStyle(fontSize: 14, height: 1.4)),
          ],
          if (profil?.boutique != null) ...[
            const SizedBox(height: 12),
            FichePratiqueBoutique(boutique: profil!.boutique!),
          ],
          if (!_estMoi && widget.auteur.id > 0) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                // Clients et chauffeurs ne peuvent pas être suivis.
                if (profil?.peutEtreSuivi ?? true) ...[
                  Expanded(child: _boutonSuivre()),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: _bouton(
                    libelle: 'Message',
                    onPressed: _ouvertureChat ? null : _contacter,
                    plein: false,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _boutonSuivre() {
    final abonne = _profil?.estAbonne ?? false;
    return _bouton(
      libelle: abonne ? 'Abonné(e)' : 'Suivre',
      onPressed: _profil == null || _suiviEnCours ? null : _basculerSuivi,
      plein: !abonne,
    );
  }

  Widget _bouton({required String libelle, required VoidCallback? onPressed, required bool plein}) {
    final forme = RoundedRectangleBorder(borderRadius: BorderRadius.circular(10));
    const taille = Size.fromHeight(38);
    return plein
        ? FilledButton(
            onPressed: onPressed,
            style: FilledButton.styleFrom(
              backgroundColor: MabokoCouleurs.secondaire,
              foregroundColor: Colors.white,
              minimumSize: taille,
              shape: forme,
            ),
            child: Text(libelle, style: const TextStyle(fontWeight: FontWeight.bold)),
          )
        : FilledButton.tonal(
            onPressed: onPressed,
            style: FilledButton.styleFrom(
              backgroundColor: context.teinteMaboko,
              foregroundColor: context.texteFortMaboko,
              minimumSize: taille,
              shape: forme,
            ),
            child: Text(libelle, style: const TextStyle(fontWeight: FontWeight.bold)),
          );
  }

  Widget _compteur(int? valeur, String libelle, {VoidCallback? onTap}) {
    final contenu = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            valeur == null ? '—' : '$valeur',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
          ),
          const SizedBox(height: 2),
          Text(libelle, style: TextStyle(fontSize: 12.5, color: context.texteSecondaireMaboko)),
        ],
      ),
    );
    if (onTap == null || _profil == null) return contenu;
    return InkWell(onTap: onTap, borderRadius: BorderRadius.circular(8), child: contenu);
  }

  Widget _grille(List<Publication>? liste, {required bool video}) {
    if (liste == null) return const ChargementEnCours();

    if (liste.isEmpty) {
      return ListView(
        children: [
          const SizedBox(height: 40),
          EtatVide(
            icone: video ? Icons.videocam_outlined : Icons.photo_camera_outlined,
            titre: video ? 'Aucune vidéo' : 'Aucune photo',
            message: _estMoi
                ? (video ? 'Vos vidéos publiées apparaîtront ici.' : 'Vos photos publiées apparaîtront ici.')
                : 'Rien de publié pour le moment.',
          ),
        ],
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.only(top: 2, bottom: 24),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 2,
        mainAxisSpacing: 2,
      ),
      itemCount: liste.length,
      itemBuilder: (_, i) => _vignette(liste[i]),
    );
  }

  Widget _vignette(Publication publication) {
    // Aperçu : la première photo de la publication. Une vidéo seule n'a pas
    // d'image fixe : on montre un fond sombre et le symbole de lecture.
    final rangPhoto = List.generate(publication.medias.length, (i) => i).where((i) => !publication.estVideo(i));
    final apercu = rangPhoto.isEmpty ? null : publication.medias[rangPhoto.first];

    return GestureDetector(
      onTap: () => _ouvrirPublication(publication),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (apercu != null)
            Image.network(
              apercu,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(color: context.teinteMaboko),
            )
          else
            Container(
              color: Colors.black87,
              alignment: Alignment.center,
              padding: const EdgeInsets.all(8),
              child: Text(
                publication.description,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 11),
              ),
            ),
          if (publication.aUneVideo)
            const Positioned(
              top: 6,
              right: 6,
              child: Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: 20),
            )
          else if (publication.medias.length > 1)
            const Positioned(
              top: 6,
              right: 6,
              child: Icon(Icons.collections_rounded, color: Colors.white, size: 18),
            ),
        ],
      ),
    );
  }
}

/// Onglets Photos / Vidéos, épinglés sous l'en-tête comme sur Instagram.
class _BarreOnglets extends SliverPersistentHeaderDelegate {
  const _BarreOnglets();

  @override
  double get minExtent => 46;

  @override
  double get maxExtent => 46;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: TabBar(
        indicatorColor: context.texteFortMaboko,
        indicatorSize: TabBarIndicatorSize.tab,
        labelColor: context.texteFortMaboko,
        unselectedLabelColor: context.texteSecondaireMaboko,
        dividerColor: context.bordureMaboko,
        tabs: const [
          Tab(icon: Icon(Icons.grid_on_rounded), iconMargin: EdgeInsets.zero),
          Tab(icon: Icon(Icons.smart_display_outlined), iconMargin: EdgeInsets.zero),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _BarreOnglets ancien) => false;
}
