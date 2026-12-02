import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/cache/cache_local.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/maboko_theme.dart';
import '../../../core/widgets/photo_publication.dart';
import '../../../core/widgets/visionneuse_photo.dart';
import '../../../core/widgets/etats.dart';
import '../../artisans/ui/artisan_profile_screen.dart';
import '../../artisans/ui/mes_stories_screen.dart';
import '../../compte/data/profil_repository.dart';
import '../../messagerie/data/messagerie_repository.dart';
import '../../messagerie/models/conversation.dart';
import '../data/fil_repository.dart';
import '../models/publication.dart';
import 'commentaires_sheet.dart';
import 'profil_public_screen.dart';

/// Fil d'actualité (§5.1.4) : stories des artisans suivis, publications de
/// leurs dernières réalisations, likes et commentaires.
class FilScreen extends StatefulWidget {
  const FilScreen({super.key, this.enTete, this.profil});

  /// Bandeau optionnel affiché au-dessus du fil (logo, recherche).
  final Widget? enTete;

  /// Profil de l'utilisateur connecté (pour le bouton "Ma Story").
  final ProfilUtilisateur? profil;

  @override
  State<FilScreen> createState() => _FilScreenState();
}

class _FilScreenState extends State<FilScreen> {
  static const _repository = FilRepository();
  static const _cleCache = 'fil';

  List<Publication> _publications = const [];
  List<StoryItem> _stories = const [];
  bool _chargement = true;
  String? _erreur;
  DateTime? _horsLigneDepuis;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    setState(() => _erreur = null);

    try {
      final resultats = await Future.wait([
        _repository.publications(),
        _repository.stories(),
      ]);

      if (!mounted) return;

      final publications = resultats[0] as List<Publication>;

      setState(() {
        _publications = publications;
        _stories = resultats[1] as List<StoryItem>;
        _chargement = false;
        _horsLigneDepuis = null;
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
                'description': p.description,
                'likesCount': p.likesCount,
                'commentsCount': p.commentsCount,
                'isLiked': p.isLiked,
                'isSaved': p.isSaved,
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

  void _ouvrirProfilAuteur(AuteurPublication auteur) {
    if (auteur.artisanId != null) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ArtisanProfileScreen(artisanId: auteur.artisanId!)),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ProfilPublicScreen(auteur: auteur)),
    );
  }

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
              const SizedBox(height: 10),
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
                  final texte =
                      '${publication.auteur.nomComplet} sur Maboko :\n${publication.description}'
                      '${publication.premierMedia != null ? '\n${publication.premierMedia}' : ''}';
                  await Clipboard.setData(ClipboardData(text: texte));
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

    return RefreshIndicator(
      color: MabokoCouleurs.secondaire,
      onRefresh: _charger,
      child: ListView(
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
          else
            ..._publications.map(_cartePublication),
        ],
      ),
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

  Widget _bandeauStories() {
    // Vérifier si l'utilisateur a une story active
    final maStory = widget.profil != null 
        ? _stories.where((s) => s.auteur.id == widget.profil!.id).firstOrNull 
        : null;

    return SizedBox(
      height: 100,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: _stories.length + (widget.profil != null ? 1 : 0),
        itemBuilder: (context, i) {
          // Ajouter "Ma story" en premier
          if (i == 0 && widget.profil != null) {
            return GestureDetector(
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const MesStoriesScreen()),
                );
                _charger();
              },
              child: Container(
                width: 76,
                margin: const EdgeInsets.symmetric(horizontal: 5),
                child: Column(
                  children: [
                    Stack(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            // Cercle vert si story active, sinon bordure grise
                            border: Border.all(
                              color: maStory != null ? MabokoCouleurs.succes : context.bordureMaboko, 
                              width: 2.5
                            ),
                          ),
                          child: CircleAvatar(
                            radius: 27,
                            backgroundColor: context.surfaceMaboko,
                            backgroundImage: widget.profil!.avatarUrl?.isNotEmpty == true
                                ? NetworkImage(widget.profil!.avatarUrl!)
                                : null,
                            child: widget.profil!.avatarUrl?.isNotEmpty == true
                                ? null
                                : const Icon(Icons.person, color: MabokoCouleurs.secondaire),
                          ),
                        ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: MabokoCouleurs.secondaire,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 1.5),
                            ),
                            child: const Icon(Icons.add, color: Colors.white, size: 14),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Ma story',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            );
          }

          final storyIndex = widget.profil != null ? i - 1 : i;
          final story = _stories[storyIndex];

          return GestureDetector(
            onTap: () => _ouvrirProfilAuteur(story.auteur),
            child: Container(
              width: 76,
              margin: const EdgeInsets.symmetric(horizontal: 5),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [MabokoCouleurs.accent, MabokoCouleurs.secondaire],
                      ),
                    ),
                    child: CircleAvatar(
                      radius: 27,
                      backgroundColor: context.surfaceMaboko,
                      backgroundImage: story.mediaUrl.isNotEmpty ? NetworkImage(story.mediaUrl) : null,
                      child: story.mediaUrl.isEmpty
                          ? const Icon(Icons.person, color: MabokoCouleurs.secondaire)
                          : null,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    story.auteur.nomComplet.split(' ').first,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11),
                  ),
                ],
              ),
            ),
          );
        },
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
                  : const Icon(Icons.handyman_rounded, color: MabokoCouleurs.secondaire, size: 20),
            ),
            title: Text(
              publication.auteur.nomComplet,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            subtitle: Text(
              publication.auteur.metier ?? '',
              style: TextStyle(fontSize: 12, color: context.texteSecondaireMaboko),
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
      return _image(publication.medias.first, publication);
    }

    return SizedBox(
      height: 320,
      child: PageView.builder(
        itemCount: publication.medias.length,
        itemBuilder: (context, i) => Stack(
          fit: StackFit.expand,
          children: [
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
          urls: publication.medias,
          legende: publication.description,
        ),
      );
    }

    return GestureDetector(
      onTap: () => VisionneusePhoto.ouvrir(
        context,
        urls: publication.medias,
        depart: rang,
        legende: publication.description,
      ),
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