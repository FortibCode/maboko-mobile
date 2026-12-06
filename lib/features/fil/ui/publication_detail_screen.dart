import 'package:flutter/material.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/maboko_theme.dart';
import '../../../core/widgets/video_publication.dart';
import '../../../core/widgets/visionneuse_photo.dart';
import '../data/fil_repository.dart';
import '../models/publication.dart';
import 'commentaires_sheet.dart';

/// Une publication ouverte depuis la grille d'un profil, comme sur Instagram :
/// photos ou vidéo, j'aime, commentaires et légende.
///
/// Renvoie `true` si l'auteur l'a supprimée, pour que la grille se recharge.
class PublicationDetailScreen extends StatefulWidget {
  const PublicationDetailScreen({super.key, required this.publication, this.estMaPublication = false});

  final Publication publication;
  final bool estMaPublication;

  @override
  State<PublicationDetailScreen> createState() => _PublicationDetailScreenState();
}

class _PublicationDetailScreenState extends State<PublicationDetailScreen> {
  static const _repository = FilRepository();

  int _page = 0;

  Publication get _pub => widget.publication;

  Future<void> _basculerLike() async {
    final avant = (aime: _pub.isLiked, compteur: _pub.likesCount);
    setState(() {
      _pub.isLiked = !avant.aime;
      _pub.likesCount += avant.aime ? -1 : 1;
    });

    try {
      final resultat = await _repository.basculerLike(_pub.id);
      if (!mounted) return;
      setState(() {
        _pub.isLiked = resultat.aime;
        _pub.likesCount = resultat.likesCount;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _pub.isLiked = avant.aime;
        _pub.likesCount = avant.compteur;
      });
      _informer(e.message, erreur: true);
    }
  }

  Future<void> _commentaires() async {
    final ajoutes = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CommentairesSheet(publication: _pub),
    );
    if (ajoutes != null && ajoutes > 0 && mounted) {
      setState(() => _pub.commentsCount += ajoutes);
    }
  }

  Future<void> _supprimer() async {
    final confirme = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer cette publication ?'),
        content: const Text('Elle sera retirée du fil d’actualité et de votre profil.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Supprimer', style: TextStyle(color: MabokoCouleurs.danger)),
          ),
        ],
      ),
    );
    if (confirme != true) return;

    try {
      await _repository.supprimerPublication(_pub.id);
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      _informer(e.message, erreur: true);
    }
  }

  void _informer(String message, {bool erreur = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: erreur ? MabokoCouleurs.danger : MabokoCouleurs.succes),
    );
  }

  List<String> get _photos => [
        for (var i = 0; i < _pub.medias.length; i++)
          if (!_pub.estVideo(i)) _pub.medias[i],
      ];

  @override
  Widget build(BuildContext context) {
    final auteur = _pub.auteur;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Publication'),
        backgroundColor: MabokoCouleurs.secondaire,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          if (widget.estMaPublication)
            IconButton(
              tooltip: 'Supprimer',
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: _supprimer,
            ),
        ],
      ),
      body: ListView(
        children: [
          ListTile(
            leading: CircleAvatar(
              backgroundColor: context.teinteMaboko,
              backgroundImage: auteur.avatarUrl?.isNotEmpty == true ? NetworkImage(auteur.avatarUrl!) : null,
              child: auteur.avatarUrl?.isNotEmpty == true
                  ? null
                  : const Icon(Icons.person, color: MabokoCouleurs.secondaire),
            ),
            title: Text(auteur.nomComplet, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: auteur.metier == null ? null : Text(auteur.metier!),
          ),
          _medias(),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
            child: Row(
              children: [
                IconButton(
                  onPressed: _basculerLike,
                  icon: Icon(
                    _pub.isLiked ? Icons.favorite : Icons.favorite_border,
                    color: _pub.isLiked ? Colors.red : null,
                  ),
                ),
                IconButton(onPressed: _commentaires, icon: const Icon(Icons.chat_bubble_outline)),
                const Spacer(),
                if (_pub.medias.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Text(
                      '${_page + 1}/${_pub.medias.length}',
                      style: TextStyle(color: context.texteSecondaireMaboko, fontSize: 12.5),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              '${_pub.likesCount} j’aime · ${_pub.commentsCount} commentaire${_pub.commentsCount > 1 ? 's' : ''}',
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Text(_pub.description, style: const TextStyle(fontSize: 14.5, height: 1.45)),
          ),
        ],
      ),
    );
  }

  Widget _medias() {
    if (_pub.medias.isEmpty) return const SizedBox.shrink();

    Widget media(int i) {
      if (_pub.estVideo(i)) return VideoPublication(url: _pub.medias[i], hauteur: 420);
      final url = _pub.medias[i];
      return GestureDetector(
        onTap: () => VisionneusePhoto.ouvrir(
          context,
          urls: _photos,
          depart: _photos.indexOf(url).clamp(0, _photos.isEmpty ? 0 : _photos.length - 1),
          legende: _pub.description,
        ),
        child: Image.network(
          url,
          height: 420,
          width: double.infinity,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(
            height: 420,
            color: context.teinteMaboko,
            child: Icon(Icons.broken_image_outlined, size: 40, color: context.bordureMaboko),
          ),
        ),
      );
    }

    if (_pub.medias.length == 1) return media(0);

    return SizedBox(
      height: 420,
      child: PageView.builder(
        itemCount: _pub.medias.length,
        onPageChanged: (i) => setState(() => _page = i),
        itemBuilder: (_, i) => media(i),
      ),
    );
  }
}
