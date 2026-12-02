import 'package:flutter/material.dart';

import '../../../core/network/api.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/maboko_theme.dart';
import '../../../core/widgets/etats.dart';
import '../../../core/widgets/choix_photo.dart';
import '../../fil/data/fil_repository.dart';
import '../../fil/models/publication.dart';

class MesStoriesScreen extends StatefulWidget {
  const MesStoriesScreen({super.key});

  @override
  State<MesStoriesScreen> createState() => _MesStoriesScreenState();
}

class _MesStoriesScreenState extends State<MesStoriesScreen> {
  static const _repository = FilRepository();

  List<StoryItem>? _stories;
  String? _erreur;
  bool _envoiEnCours = false;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    setState(() => _erreur = null);
    try {
      // On récupère nos propres stories via l'endpoint dédié
      final reponse = await api.get('/stories/me');
      final liste = (reponse['data'] as List?) ?? [];

      if (!mounted) return;
      setState(() {
        _stories = liste
            .map((json) => StoryItem.depuisJson(json as Map<String, dynamic>))
            .toList();
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _erreur = e.message);
    }
  }

  /// Publie une nouvelle story.
  ///
  /// [choisirPhoto] renvoie déjà une chaîne Base64 (`data:image/jpeg;base64,...`).
  /// On la passe directement à l'API via [FilRepository.publierStory], qui
  /// sait formater la requête (`media_url`). Aucun champ `type` n'est attendu
  /// par le backend : il détecte le format tout seul.
  Future<void> _publierStory() async {
    final photo = await choisirPhoto(context);
    if (photo == null || !mounted) return;

    setState(() => _envoiEnCours = true);

    try {
      await _repository.publierStory(media: photo);

      await _charger();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Story publiée ! Elle disparaîtra dans 24 heures.'),
          backgroundColor: MabokoCouleurs.succes,
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur : ${e.message}'),
          backgroundColor: MabokoCouleurs.danger,
        ),
      );
    } finally {
      if (mounted) setState(() => _envoiEnCours = false);
    }
  }

  Future<void> _supprimerStory(int id) async {
    try {
      await api.delete('/stories/$id');
      await _charger();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Story supprimée.'),
          backgroundColor: MabokoCouleurs.succes,
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: MabokoCouleurs.danger,
        ),
      );
    }
  }

  void _voirVues(int storyId) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => StoryVuesScreen(storyId: storyId)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.fondMaboko,
      appBar: AppBar(
        title: const Text('Mes stories'),
        backgroundColor: MabokoCouleurs.secondaire,
        foregroundColor: Colors.white,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _envoiEnCours ? null : _publierStory,
        backgroundColor: MabokoCouleurs.secondaire,
        icon: _envoiEnCours
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
              )
            : const Icon(Icons.add_a_photo, color: Colors.white),
        label: Text(
          _envoiEnCours ? 'Publication…' : 'Publier',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      body: _erreur != null
          ? EtatErreur(message: _erreur!, onReessayer: _charger)
          : _stories == null
              ? const ChargementEnCours()
              : _stories!.isEmpty
                  ? const EtatVide(
                      icone: Icons.auto_stories_outlined,
                      titre: 'Aucune story active',
                      message:
                          'Clique sur « Publier » en bas à droite pour ajouter '
                          'ta première story. Elle sera visible 24 h.',
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: 0.8,
                      ),
                      itemCount: _stories!.length,
                      itemBuilder: (context, index) {
                        final story = _stories![index];

                        return GestureDetector(
                          onTap: () => _voirVues(story.id),
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              color: context.teinteMaboko,
                              image: story.mediaUrl.isNotEmpty
                                  ? DecorationImage(
                                      image: NetworkImage(story.mediaUrl),
                                      fit: BoxFit.cover,
                                    )
                                  : null,
                            ),
                            child: Stack(
                              children: [
                                // Bouton de suppression
                                Positioned(
                                  top: 6,
                                  right: 6,
                                  child: IconButton(
                                    icon: const Icon(Icons.delete,
                                        color: Colors.white),
                                    style: IconButton.styleFrom(
                                      backgroundColor: Colors.black45,
                                    ),
                                    onPressed: () => _supprimerStory(story.id),
                                  ),
                                ),
                                // Badge « Vues » en bas
                                Positioned(
                                  bottom: 8,
                                  left: 8,
                                  right: 8,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: Colors.black54,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.remove_red_eye,
                                            color: Colors.white, size: 14),
                                        SizedBox(width: 4),
                                        Text(
                                          'Vues',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
    );
  }
}

/// Écran listant les personnes ayant vu une story.
class StoryVuesScreen extends StatefulWidget {
  const StoryVuesScreen({super.key, required this.storyId});

  final int storyId;

  @override
  State<StoryVuesScreen> createState() => _StoryVuesScreenState();
}

class _StoryVuesScreenState extends State<StoryVuesScreen> {
  List<dynamic>? _vues;
  String? _erreur;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    try {
      final reponse = await api.get('/stories/${widget.storyId}/vues');
      if (!mounted) return;
      setState(() => _vues = reponse['data']);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _erreur = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.fondMaboko,
      appBar: AppBar(
        title: const Text('Vues de la story'),
        backgroundColor: MabokoCouleurs.secondaire,
        foregroundColor: Colors.white,
      ),
      body: _erreur != null
          ? EtatErreur(message: _erreur!, onReessayer: _charger)
          : _vues == null
              ? const ChargementEnCours()
              : _vues!.isEmpty
                  ? const EtatVide(
                      icone: Icons.visibility_off_outlined,
                      titre: 'Aucune vue',
                      message: 'Personne n’a encore vu cette story.',
                    )
                  : ListView.separated(
                      itemCount: _vues!.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final vue = _vues![index];
                        final avatarUrl = vue['avatarUrl'] as String?;

                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor:
                                MabokoCouleurs.secondaire.withValues(alpha: 0.12),
                            backgroundImage: avatarUrl?.isNotEmpty == true
                                ? NetworkImage(avatarUrl!)
                                : null,
                            child: avatarUrl?.isNotEmpty == true
                                ? null
                                : const Icon(Icons.person,
                                    color: MabokoCouleurs.secondaire),
                          ),
                          title: Text(
                            '${vue['prenom'] ?? ''} ${vue['nom'] ?? ''}'.trim(),
                          ),
                          trailing: const Icon(Icons.remove_red_eye,
                              size: 16, color: Colors.grey),
                        );
                      },
                    ),
    );
  }
}