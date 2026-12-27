import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/cache/cache_local.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/maboko_theme.dart';
import '../../../core/widgets/photo_publication.dart';
import '../../../core/widgets/video_publication.dart';
import '../../../core/widgets/visionneuse_photo.dart';
import '../../../core/widgets/etats.dart';
import '../../boutiques/ui/badge_boutique.dart';
import '../../compte/data/profil_repository.dart';
import '../../messagerie/data/messagerie_repository.dart';
import '../../messagerie/models/conversation.dart';
import '../data/fil_repository.dart';
import '../models/publication.dart';
import 'commentaires_sheet.dart';
import 'creer_story_screen.dart';
import 'lecteur_stories_screen.dart';
import 'profil_public_screen.dart';

/// Fil d'actualité (§5.1.4) : stories des artisans suivis, publications de
/// leurs dernières réalisations, likes et commentaires.
class FilScreen extends StatefulWidget {
  const FilScreen({super.key, this.enTete, this.profil, this.onMaStoryActive});

  /// Bandeau optionnel affiché au-dessus du fil (logo, recherche).
  final Widget? enTete;

  /// Profil de l'utilisateur connecté (pour le bouton "Ma Story").
  final ProfilUtilisateur? profil;

  /// Prévient l'accueil quand j'ai (ou n'ai plus) de story en ligne.
  final ValueChanged<bool>? onMaStoryActive;

  @override
  State<FilScreen> createState() => _FilScreenState();
}

class _FilScreenState extends State<FilScreen> {
  static const _repository = FilRepository();
  static const _cleCache = 'fil';

  List<Publication> _publications = const [];
  List<StoryItem> _stories = const [];

  /// Mes stories en ligne : allument le cercle vert de « Ma story ».
  List<StoryItem> _mesStories = const [];
  bool _chargement = true;
  String? _erreur;
  DateTime? _horsLigneDepuis;

  // Fil « Pour toi » : une graine par ouverture ou rafraîchissement, puis
  // les pages suivantes au fil du défilement, comme sur Instagram.
  final _defilement = ScrollController();
  final _hasard = Random();
  int _graine = 0;
  int _page = 1;
  bool _derniere = true;
  bool _suiteEnCours = false;

  // Publications vues, envoyées par lots : elles descendront au prochain
  // rafraîchissement.
  final Set<int> _vuesEnvoyees = {};
  final Set<int> _vuesAEnvoyer = {};
  Timer? _envoiVues;

  // Bulle « Nouvelles publications ».
  DateTime _ouvertLe = DateTime.now();
  int _nouvelles = 0;
  Timer? _veilleNouveautes;

  @override
  void initState() {
    super.initState();
    _defilement.addListener(_auDefilement);
    _envoiVues = Timer.periodic(const Duration(seconds: 8), (_) => _envoyerVues());
    _veilleNouveautes = Timer.periodic(const Duration(seconds: 60), (_) => _verifierNouveautes());
    _charger();
  }

  @override
  void dispose() {
    _envoiVues?.cancel();
    _veilleNouveautes?.cancel();
    _envoyerVues();
    _defilement.dispose();
    super.dispose();
  }

  void _auDefilement() {
    if (_derniere || _suiteEnCours || !_defilement.hasClients) return;
    if (_defilement.position.extentAfter < 900) _chargerSuite();
  }

  Future<void> _chargerSuite() async {
    setState(() => _suiteEnCours = true);
    try {
      final page = await _repository.pourToi(graine: _graine, page: _page + 1);
      if (!mounted) return;
      final dejaLa = _publications.map((p) => p.id).toSet();
      setState(() {
        _publications = [
          ..._publications,
          ...page.publications.where((p) => !dejaLa.contains(p.id)),
        ];
        _page++;
        _derniere = page.derniere;
      });
    } on ApiException {
      // La suite se rechargera au prochain défilement.
    } finally {
      if (mounted) setState(() => _suiteEnCours = false);
    }
  }

  /// Retient qu'une publication a été affichée (au plus une fois).
  void _marquerVue(int id) {
    if (id <= 0 || _vuesEnvoyees.contains(id)) return;
    _vuesAEnvoyer.add(id);
    if (_vuesAEnvoyer.length >= 15) _envoyerVues();
  }

  Future<void> _envoyerVues() async {
    if (_vuesAEnvoyer.isEmpty) return;
    final lot = _vuesAEnvoyer.take(100).toList();
    _vuesAEnvoyer.removeAll(lot);
    _vuesEnvoyees.addAll(lot);
    try {
      await _repository.marquerVues(lot);
    } on ApiException {
      // Perdues sans gravité : seul le classement du prochain fil en pâtit.
    }
  }

  Future<void> _verifierNouveautes() async {
    if (!mounted || _chargement) return;
    try {
      final nombre = await _repository.nouveautes(_ouvertLe);
      if (mounted && nombre != _nouvelles) setState(() => _nouvelles = nombre);
    } on ApiException {
      // Bulle facultative.
    }
  }

  /// Toucher la bulle : retour en haut et fil rafraîchi.
  Future<void> _voirNouveautes() async {
    if (_defilement.hasClients) {
      await _defilement.animateTo(0, duration: const Duration(milliseconds: 400), curve: Curves.easeOut);
    }
    await _charger();
  }

  @override
  void didUpdateWidget(covariant FilScreen ancien) {
    super.didUpdateWidget(ancien);
    // L'accueil charge le profil après le fil : dès qu'il arrive, on
    // récupère mes stories pour allumer (ou non) le cercle vert.
    if (widget.profil?.id != ancien.profil?.id && widget.profil != null) {
      _chargerMesStories();
    }
  }

  Future<void> _chargerMesStories() async {
    try {
      final mesStories = await _repository.mesStories(auteur: _moi);
      if (!mounted) return;
      setState(() => _mesStories = mesStories);
      widget.onMaStoryActive?.call(mesStories.isNotEmpty);
    } on ApiException {
      // Sans cette liste, seul le cercle vert manque.
    }
  }

  Future<void> _charger() async {
    setState(() => _erreur = null);

    try {
      // Les vues en attente comptent dans le nouveau classement.
      await _envoyerVues();
      final graine = _hasard.nextInt(1 << 31);
      final ouvertLe = DateTime.now();
      final resultats = await Future.wait<Object>([
        _repository.pourToi(graine: graine),
        _repository.stories(),
      ]);

      if (!mounted) return;

      final premiere = resultats[0] as PageFil;
      final publications = premiere.publications;

      // Facultatif : sans cette liste, seul le cercle vert manque.
      var mesStories = _mesStories;
      if (widget.profil != null) {
        try {
          mesStories = await _repository.mesStories(auteur: _moi);
        } on ApiException {
          // On garde la liste précédente.
        }
      }
      if (!mounted) return;

      widget.onMaStoryActive?.call(mesStories.isNotEmpty);
      setState(() {
        _mesStories = mesStories;
        _publications = publications;
        _stories = resultats[1] as List<StoryItem>;
        _chargement = false;
        _horsLigneDepuis = null;
        _graine = graine;
        _page = 1;
        _derniere = premiere.derniere;
        _ouvertLe = ouvertLe;
        _nouvelles = 0;
      });

      await _mettreEnCache(publications);
    } on ApiException catch (e) {
      if (!mounted) return;
      final secours = await _lireCache();
      if (!mounted) return;

      setState(() {
        if (secours != null && _publications.isEmpty) {
          _publications = secours.publications;
          _horsLigneDepuis = secours.date;
          _erreur = null;
        } else {
          _erreur = e.message;
        }
        _chargement = false;
      });
    }
  }

  Future<void> _mettreEnCache(List<Publication> publications) async {
    await CacheLocal.ecrire(
      _cleCache,
      publications
          .map((p) => {
                'id': p.id,
                'auteur': {
                  'id': p.auteur.id,
                  'artisanId': p.auteur.artisanId,
                  'role': p.auteur.role,
                  'nomComplet': p.auteur.nomComplet,
                  'avatarUrl': p.auteur.avatarUrl,
                  'metier': p.auteur.metier,
                  'matricule': p.auteur.matricule,
                },
                'medias': p.medias,
                'typesMedias': p.typesMedias,
                'description': p.description,
                'likesCount': p.likesCount,
                'commentsCount': p.commentsCount,
                'isLiked': p.isLiked,
                'isSaved': p.isSaved,
                'auteurEnConfiance': p.auteurEnConfiance,
                'publieLe': p.publieLe?.toIso8601String(),
              })
          .toList(),
    );
  }

  Future<({List<Publication> publications, DateTime date})?> _lireCache() async {
    final entree = await CacheLocal.lire(_cleCache);
    if (entree == null || entree.contenu is! List) return null;

    final publications = (entree.contenu as List)
        .map((p) => Publication.depuisJson(p as Map<String, dynamic>))
        .toList();

    return publications.isEmpty ? null : (publications: publications, date: entree.enregistreLe);
  }

  Future<void> _basculerLike(Publication publication) async {
    final avant = (aime: publication.isLiked, compteur: publication.likesCount);

    setState(() {
      publication.isLiked = !avant.aime;
      publication.likesCount += avant.aime ? -1 : 1;
    });

    try {
      final resultat = await _repository.basculerLike(publication.id);
      if (!mounted) return;
      setState(() {
        publication.isLiked = resultat.aime;
        publication.likesCount = resultat.likesCount;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        publication.isLiked = avant.aime;
        publication.likesCount = avant.compteur;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: MabokoCouleurs.danger),
      );
    }
  }

  Future<void> _ouvrirCommentaires(Publication publication) async {
    final ajoutes = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CommentairesSheet(publication: publication),
    );

    if (ajoutes != null && ajoutes > 0 && mounted) {
      setState(() => publication.commentsCount += ajoutes);
    }
  }

  /// Toucher un nom ouvre le profil public façon Instagram : photo, bio,
  /// publications. La fiche prestataire (devis, zone, avis) reste accessible
  /// depuis la recherche et les métiers.
  void _ouvrirProfilAuteur(AuteurPublication auteur) {
    if (auteur.id <= 0) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProfilPublicScreen(auteur: auteur, estMonProfil: auteur.id == widget.profil?.id),
      ),
    );
  }

  /// Photos seules d'une publication, pour la visionneuse plein écran.
  static List<String> _photos(Publication publication) => [
        for (var i = 0; i < publication.medias.length; i++)
          if (!publication.estVideo(i)) publication.medias[i],
      ];

  Future<void> _basculerEnregistrement(Publication publication) async {
    final avant = publication.isSaved;
    setState(() => publication.isSaved = !avant);

    try {
      final enregistre = await _repository.basculerEnregistrement(publication.id);
      if (!mounted) return;
      setState(() => publication.isSaved = enregistre);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            enregistre
                ? 'Publication ajoutée à vos enregistrements.'
                : 'Publication retirée des enregistrements.',
          ),
          backgroundColor: MabokoCouleurs.secondaire,
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => publication.isSaved = avant);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: MabokoCouleurs.danger),
      );
    }
  }

  /// Ajoute l'auteur à « Mes artisans de confiance » (ou l'en retire).
  /// Toutes ses publications du fil suivent le nouvel état.
  Future<void> _basculerConfiance(Publication publication) async {
    final artisanId = publication.auteur.artisanId;
    if (artisanId == null) return;

    void appliquer(bool valeur) {
      for (final p in _publications) {
        if (p.auteur.artisanId == artisanId) p.auteurEnConfiance = valeur;
      }
    }

    final avant = publication.auteurEnConfiance;
    setState(() => appliquer(!avant));

    try {
      final favori = await _repository.basculerConfiance(artisanId);
      if (!mounted) return;
      setState(() => appliquer(favori));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            favori
                ? '${publication.auteur.nomComplet} ajouté à vos artisans de confiance.'
                : '${publication.auteur.nomComplet} retiré de vos artisans de confiance.',
          ),
          backgroundColor: MabokoCouleurs.secondaire,
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => appliquer(avant));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: MabokoCouleurs.danger),
      );
    }
  }

  /// Texte partagé hors de l'application : l'auteur, son métier, la
  /// légende, la photo et une invitation à le retrouver sur Maboko.
  String _texteDePartage(Publication publication) {
    final auteur = publication.auteur;
    final metier = auteur.metier?.isNotEmpty == true ? ' (${auteur.metier})' : '';
    final photo = _photos(publication).isNotEmpty ? _photos(publication).first : publication.premierMedia;

    return [
      '${auteur.nomComplet}$metier sur Maboko :',
      if (publication.description.isNotEmpty) '« ${publication.description} »',
      if (photo != null) photo,
      'Retrouvez ${auteur.nomComplet.split(' ').first} et ses réalisations dans l’application Maboko.',
    ].join('\n\n');
  }

  Future<void> _partagerSurWhatsApp(Publication publication) async {
    final lien = Uri.parse('https://wa.me/?text=${Uri.encodeComponent(_texteDePartage(publication))}');
    final ouvert = await launchUrl(lien, mode: LaunchMode.externalApplication);
    if (!ouvert && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('WhatsApp est introuvable sur ce téléphone.'),
          backgroundColor: MabokoCouleurs.danger,
        ),
      );
    }
  }

  Future<void> _partagerPublication(Publication publication) async {
    const messagerie = MessagerieRepository();
    List<Conversation> conversations = const [];
    try {
      conversations = await messagerie.conversations();
    } catch (_) {}

    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.surfaceMaboko,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: context.bordureMaboko,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Partager la publication',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              ListTile(
                dense: true,
                leading: const Icon(Icons.chat_rounded, color: Color(0xFF25D366)),
                title: const Text('Partager sur WhatsApp'),
                subtitle: const Text('À un contact ou dans un groupe'),
                onTap: () {
                  Navigator.pop(ctx);
                  _partagerSurWhatsApp(publication);
                },
              ),
              const Divider(),
              if (conversations.isNotEmpty) ...[
                Text(
                  'Envoyer dans une conversation Maboko',
                  style: TextStyle(fontSize: 12.5, color: context.texteSecondaireMaboko),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 180,
                  child: ListView.builder(
                    itemCount: conversations.length,
                    itemBuilder: (_, i) {
                      final conv = conversations[i];
                      return ListTile(
                        dense: true,
                        leading: CircleAvatar(
                          backgroundColor: MabokoCouleurs.secondaire.withValues(alpha: 0.12),
                          backgroundImage: conv.interlocuteur.avatarUrl?.isNotEmpty == true
                              ? NetworkImage(conv.interlocuteur.avatarUrl!)
                              : null,
                          child: conv.interlocuteur.avatarUrl?.isNotEmpty == true
                              ? null
                              : const Icon(Icons.person, color: MabokoCouleurs.secondaire, size: 18),
                        ),
                        title: Text(
                          conv.interlocuteur.nomComplet,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: const Icon(Icons.send_rounded, size: 18, color: MabokoCouleurs.secondaire),
                        onTap: () async {
                          Navigator.pop(ctx);
                          final textePartage =
                              'Publication de ${publication.auteur.nomComplet} :\n${publication.description}';
                          try {
                            await messagerie.envoyer(
                              conv.id,
                              textePartage,
                              media: publication.premierMedia,
                            );
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Envoyé à ${conv.interlocuteur.nomComplet}.'),
                                backgroundColor: MabokoCouleurs.succes,
                              ),
                            );
                          } on ApiException catch (e) {
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(e.message), backgroundColor: MabokoCouleurs.danger),
                            );
                          }
                        },
                      );
                    },
                  ),
                ),
                const Divider(),
              ],
              ListTile(
                dense: true,
                leading: const Icon(Icons.copy_rounded, color: MabokoCouleurs.secondaire),
                title: const Text('Copier le texte de la publication'),
                onTap: () async {
                  Navigator.pop(ctx);
                  await Clipboard.setData(ClipboardData(text: _texteDePartage(publication)));
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Publication copiée dans le presse-papiers.'),
                      backgroundColor: MabokoCouleurs.succes,
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_chargement) return const ChargementEnCours();

    if (_erreur != null && _publications.isEmpty) {
      return EtatErreur(message: _erreur!, onReessayer: _charger);
    }

    final fil = RefreshIndicator(
      color: MabokoCouleurs.secondaire,
      onRefresh: _charger,
      child: ListView(
        controller: _defilement,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          if (widget.enTete != null) widget.enTete!,
          if (_horsLigneDepuis != null) _bandeauHorsLigne(),
          _bandeauStories(),
          const Divider(height: 20, thickness: 0.5),
          if (_publications.isEmpty)
            const SizedBox(
              height: 320,
              child: EtatVide(
                icone: Icons.photo_library_outlined,
                titre: 'Le fil est encore vide',
                message: 'Suivez des artisans pour voir leurs réalisations '
                    'apparaître ici dès qu’ils publient.',
              ),
            )
          else ...[
            ..._publications.map((p) => _SuiviVue(
                  key: ValueKey('vue-${p.id}'),
                  onVue: () => _marquerVue(p.id),
                  child: _cartePublication(p),
                )),
            if (_suiteEnCours)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              )
            else if (_derniere && _publications.length > 5)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 8),
                child: Column(
                  children: [
                    const Icon(Icons.check_circle_outline_rounded, color: MabokoCouleurs.succes, size: 32),
                    const SizedBox(height: 6),
                    const Text('Vous êtes à jour', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 2),
                    Text(
                      'Tirez vers le bas pour actualiser le fil.',
                      style: TextStyle(fontSize: 12.5, color: context.texteSecondaireMaboko),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );

    return Stack(
      children: [
        fil,
        if (_nouvelles > 0)
          Positioned(
            top: 12,
            left: 0,
            right: 0,
            child: Center(
              child: Material(
                color: MabokoCouleurs.secondaire,
                elevation: 4,
                borderRadius: BorderRadius.circular(22),
                child: InkWell(
                  borderRadius: BorderRadius.circular(22),
                  onTap: _voirNouveautes,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.arrow_upward_rounded, size: 16, color: Colors.white),
                        const SizedBox(width: 6),
                        Text(
                          _nouvelles == 1 ? '1 nouvelle publication' : '$_nouvelles nouvelles publications',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _bandeauHorsLigne() {
    final ecart = DateTime.now().difference(_horsLigneDepuis!);
    final quand = ecart.inMinutes < 60
        ? 'il y a ${ecart.inMinutes} min'
        : 'il y a ${ecart.inHours} h';

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: MabokoCouleurs.accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.cloud_off_rounded, size: 18, color: MabokoCouleurs.accent),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Hors connexion — fil enregistré $quand.',
              style: TextStyle(fontSize: 12.5, color: context.texteFortMaboko),
            ),
          ),
          TextButton(
            onPressed: _charger,
            style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)),
            child: const Text('Réessayer', style: TextStyle(fontSize: 12.5)),
          ),
        ],
      ),
    );
  }

  AuteurPublication? get _moi {
    final profil = widget.profil;
    if (profil == null) return null;
    return AuteurPublication(
      id: profil.id,
      nomComplet: profil.nomComplet.isNotEmpty ? profil.nomComplet : 'Moi',
      avatarUrl: profil.avatarUrl,
      role: profil.role,
    );
  }

  Future<void> _creerStory() async {
    final publiee = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const CreerStoryScreen()),
    );
    if (publiee == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Story publiée ! Elle restera visible 24 heures.'),
          backgroundColor: MabokoCouleurs.succes,
        ),
      );
      await _charger();
    }
  }

  Future<void> _voirMesStories() async {
    final moi = _moi;
    if (moi == null || _mesStories.isEmpty) return _creerStory();
    await LecteurStoriesScreen.ouvrir(
      context,
      groupes: [GroupeStories(moi, List.of(_mesStories))],
      monId: moi.id,
    );
    if (mounted) await _charger();
  }

  Future<void> _voirStories(List<GroupeStories> groupes, int depart) async {
    await LecteurStoriesScreen.ouvrir(
      context,
      groupes: groupes,
      groupeDepart: depart,
      monId: widget.profil?.id,
    );
    // Les stories vues sont marquées en place : on redessine les cercles.
    if (mounted) setState(() {});
  }

  Widget _bandeauStories() {
    final moi = _moi;
    final groupes = GroupeStories.regrouper(
      _stories.where((s) => s.auteur.id != moi?.id).toList(),
    );

    if (moi == null && groupes.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 104,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: groupes.length + (moi != null ? 1 : 0),
        itemBuilder: (context, i) {
          if (moi != null && i == 0) return _bulleMaStory(moi);

          final index = moi != null ? i - 1 : i;
          final groupe = groupes[index];
          return _bulleStory(
            nom: groupe.auteur.nomComplet.split(' ').first,
            avatarUrl: groupe.auteur.avatarUrl,
            // Pas encore vue : dégradé Maboko. Déjà vue : gris.
            anneau: groupe.toutesVues
                ? BoxDecoration(shape: BoxShape.circle, border: Border.all(color: context.bordureMaboko, width: 2))
                : const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: [MabokoCouleurs.accent, MabokoCouleurs.secondaire],
                    ),
                  ),
            onTap: () => _voirStories(groupes, index),
          );
        },
      ),
    );
  }

  Widget _bulleMaStory(AuteurPublication moi) {
    final active = _mesStories.isNotEmpty;

    return _bulleStory(
      nom: 'Ma story',
      avatarUrl: moi.avatarUrl,
      gras: true,
      // Cercle vert dès qu'une story est en ligne, comme sur Instagram.
      anneau: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: active ? MabokoCouleurs.succes : context.bordureMaboko, width: 3),
      ),
      onTap: _voirMesStories,
      badge: GestureDetector(
        onTap: _creerStory,
        child: Container(
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: MabokoCouleurs.secondaire,
            shape: BoxShape.circle,
            border: Border.all(color: Theme.of(context).scaffoldBackgroundColor, width: 2),
          ),
          child: const Icon(Icons.add, color: Colors.white, size: 15),
        ),
      ),
    );
  }

  Widget _bulleStory({
    required String nom,
    required String? avatarUrl,
    required BoxDecoration anneau,
    required VoidCallback onTap,
    Widget? badge,
    bool gras = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 76,
        margin: const EdgeInsets.symmetric(horizontal: 4),
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  padding: const EdgeInsets.all(2.5),
                  decoration: anneau,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: Theme.of(context).scaffoldBackgroundColor,
                      shape: BoxShape.circle,
                    ),
                    child: CircleAvatar(
                      radius: 27,
                      backgroundColor: context.surfaceMaboko,
                      backgroundImage: avatarUrl?.isNotEmpty == true ? NetworkImage(avatarUrl!) : null,
                      child: avatarUrl?.isNotEmpty == true
                          ? null
                          : const Icon(Icons.person, color: MabokoCouleurs.secondaire),
                    ),
                  ),
                ),
                if (badge != null) Positioned(bottom: 0, right: 0, child: badge),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              nom,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, fontWeight: gras ? FontWeight.w600 : FontWeight.normal),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cartePublication(Publication publication) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      color: Theme.of(context).cardColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            onTap: () => _ouvrirProfilAuteur(publication.auteur),
            leading: CircleAvatar(
              backgroundColor: Theme.of(context).scaffoldBackgroundColor,
              backgroundImage: publication.auteur.avatarUrl?.isNotEmpty == true
                  ? NetworkImage(publication.auteur.avatarUrl!)
                  : null,
              child: publication.auteur.avatarUrl?.isNotEmpty == true
                  ? null
                  : Icon(
                      publication.auteur.estBoutique ? Icons.storefront_rounded : Icons.handyman_rounded,
                      color: MabokoCouleurs.secondaire,
                      size: 20,
                    ),
            ),
            title: Row(
              children: [
                Flexible(
                  child: Text(
                    publication.auteur.nomComplet,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
                if (publication.auteur.estBoutique) ...[
                  const SizedBox(width: 6),
                  const BadgeBoutique(),
                ],
              ],
            ),
            subtitle: Text(
              publication.auteur.metier ?? '',
              style: TextStyle(fontSize: 12, color: context.texteSecondaireMaboko),
            ),
            trailing: publication.auteur.artisanId == null || publication.auteur.id == widget.profil?.id
                ? null
                : IconButton(
                    tooltip: publication.auteurEnConfiance
                        ? 'Retirer de mes artisans de confiance'
                        : 'Ajouter à mes artisans de confiance',
                    onPressed: () => _basculerConfiance(publication),
                    icon: Icon(
                      publication.auteurEnConfiance ? Icons.star_rounded : Icons.star_outline_rounded,
                      color: publication.auteurEnConfiance ? Colors.amber.shade700 : MabokoCouleurs.principale,
                    ),
                  ),
          ),
          if (publication.premierMedia != null)
            _media(publication),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: Row(
              children: [
                _actionIcone(
                  icone: publication.isLiked ? Icons.favorite : Icons.favorite_border,
                  couleur: publication.isLiked ? Colors.red : MabokoCouleurs.principale,
                  valeur: publication.likesCount,
                  onTap: () => _basculerLike(publication),
                ),
                const SizedBox(width: 18),
                _actionIcone(
                  icone: Icons.chat_bubble_outline,
                  couleur: MabokoCouleurs.principale,
                  valeur: publication.commentsCount,
                  onTap: () => _ouvrirCommentaires(publication),
                ),
                const SizedBox(width: 18),
                _actionIcone(
                  icone: Icons.send_outlined,
                  couleur: MabokoCouleurs.principale,
                  valeur: 0,
                  onTap: () => _partagerPublication(publication),
                ),
                const Spacer(),
                _actionIcone(
                  icone: publication.isSaved ? Icons.bookmark : Icons.bookmark_border,
                  couleur: publication.isSaved ? MabokoCouleurs.secondaire : MabokoCouleurs.principale,
                  valeur: 0,
                  onTap: () => _basculerEnregistrement(publication),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 14),
            child: Text(publication.description, style: const TextStyle(fontSize: 14, height: 1.4)),
          ),
        ],
      ),
    );
  }

  Widget _media(Publication publication) {
    if (publication.medias.length == 1) {
      return publication.estVideo(0)
          ? VideoPublication(url: publication.medias.first)
          : _image(publication.medias.first, publication);
    }

    return SizedBox(
      height: 320,
      child: PageView.builder(
        itemCount: publication.medias.length,
        itemBuilder: (context, i) => Stack(
          fit: StackFit.expand,
          children: [
            if (publication.estVideo(i))
              VideoPublication(url: publication.medias[i])
            else
              _image(publication.medias[i], publication, rang: i),
            Positioned(
              top: 10,
              right: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${i + 1}/${publication.medias.length}',
                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _image(String url, Publication publication, {int rang = 0}) {
    if (publication.medias.length == 1) {
      return PhotoPublication(
        url: url,
        onTap: () => VisionneusePhoto.ouvrir(
          context,
          urls: _photos(publication),
          legende: publication.description,
        ),
      );
    }

    return GestureDetector(
      onTap: () {
        // Le rang parmi les photos seules, les vidéos étant exclues.
        final photos = _photos(publication);
        VisionneusePhoto.ouvrir(
          context,
          urls: photos,
          depart: photos.indexOf(url).clamp(0, photos.isEmpty ? 0 : photos.length - 1),
          legende: publication.description,
        );
      },
      child: Image.network(
        url,
        height: 320,
        width: double.infinity,
        fit: BoxFit.cover,
        loadingBuilder: (context, enfant, progression) {
          if (progression == null) return enfant;

          return Container(
            height: 320,
            color: context.teinteMaboko,
            child: const Center(
              child: CircularProgressIndicator(color: MabokoCouleurs.secondaire, strokeWidth: 2),
            ),
          );
        },
        errorBuilder: (_, __, ___) => Container(
          height: 320,
          color: context.teinteMaboko,
          child: Icon(Icons.broken_image_outlined, size: 40, color: context.bordureMaboko),
        ),
      ),
    );
  }

  Widget _actionIcone({
    required IconData icone,
    required Color couleur,
    required int valeur,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icone, size: 22, color: couleur),
            if (valeur > 0) ...[
              const SizedBox(width: 6),
              Text(
                '$valeur',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Signale qu'une publication arrive à l'écran. La liste ne construit une
/// carte qu'à l'approche de la zone visible : c'est ce moment qui compte
/// comme une vue, pas le simple chargement de la page.
class _SuiviVue extends StatelessWidget {
  const _SuiviVue({super.key, required this.onVue, required this.child});

  final VoidCallback onVue;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Un onglet caché (IndexedStack) est signalé invisible : rien n'y est vu.
    // La carte se reconstruit quand l'onglet redevient visible.
    if (Visibility.of(context)) onVue();
    return child;
  }
}
