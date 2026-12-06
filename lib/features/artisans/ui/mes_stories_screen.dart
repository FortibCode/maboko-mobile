import 'package:flutter/material.dart';

import '../../../core/network/api.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/maboko_theme.dart';
import '../../../core/widgets/etats.dart';
import '../../compte/data/profil_repository.dart';
import '../../fil/data/fil_repository.dart';
import '../../fil/models/publication.dart';
import '../../fil/ui/creer_story_screen.dart';
import '../../fil/ui/lecteur_stories_screen.dart';

/// Mes stories en ligne (24 h) : aperçu, nombre de vues, suppression.
class MesStoriesScreen extends StatefulWidget {
  const MesStoriesScreen({super.key});

  @override
  State<MesStoriesScreen> createState() => _MesStoriesScreenState();
}

class _MesStoriesScreenState extends State<MesStoriesScreen> {
  static const _repository = FilRepository();

  List<StoryItem>? _stories;
  AuteurPublication? _moi;
  String? _erreur;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    setState(() => _erreur = null);
    try {
      if (_moi == null) {
        final profil = await const ProfilRepository().moi();
        _moi = AuteurPublication(
          id: profil.id,
          nomComplet: profil.nomComplet,
          avatarUrl: profil.avatarUrl,
          role: profil.role,
        );
      }
      final stories = await _repository.mesStories(auteur: _moi);
      if (!mounted) return;
      setState(() => _stories = stories);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _erreur = e.message);
    }
  }

  Future<void> _publierStory() async {
    final publiee = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const CreerStoryScreen()),
    );
    if (publiee != true || !mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Story publiée ! Elle disparaîtra dans 24 heures.'),
        backgroundColor: MabokoCouleurs.succes,
      ),
    );
    await _charger();
  }

  Future<void> _supprimerStory(int id) async {
    try {
      await _repository.supprimerStory(id);
      await _charger();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Story supprimée.'), backgroundColor: MabokoCouleurs.succes),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: MabokoCouleurs.danger),
      );
    }
  }

  Future<void> _lire(int index) async {
    final moi = _moi;
    if (moi == null || _stories == null) return;

    // Le lecteur reprend à la première story « non vue » : pour l'auteur,
    // on part de celle qu'il a touchée.
    final liste = List.of(_stories!);
    for (var i = 0; i < liste.length; i++) {
      liste[i].dejaVue = i < index;
    }
    await LecteurStoriesScreen.ouvrir(
      context,
      groupes: [GroupeStories(moi, liste)],
      monId: moi.id,
    );
    if (mounted) await _charger();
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
        onPressed: _publierStory,
        backgroundColor: MabokoCouleurs.secondaire,
        icon: const Icon(Icons.add_circle_outline_rounded, color: Colors.white),
        label: const Text(
          'Nouvelle story',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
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
                      message: 'Touchez « Nouvelle story » pour publier un texte, '
                          'une photo ou une vidéo. Elle restera visible 24 h.',
                    )
                  : RefreshIndicator(
                      color: MabokoCouleurs.secondaire,
                      onRefresh: _charger,
                      child: GridView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: 0.62,
                        ),
                        itemCount: _stories!.length,
                        itemBuilder: (context, index) => _vignette(_stories![index], index),
                      ),
                    ),
    );
  }

  Widget _vignette(StoryItem story, int index) {
    return GestureDetector(
      onTap: () => _lire(index),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _apercu(story),
            if (story.estVideo)
              const Center(child: Icon(Icons.play_circle_fill_rounded, color: Colors.white70, size: 46)),
            Positioned(
              top: 6,
              right: 6,
              child: IconButton(
                icon: const Icon(Icons.delete, color: Colors.white),
                tooltip: 'Supprimer',
                style: IconButton.styleFrom(backgroundColor: Colors.black45),
                onPressed: () => _supprimerStory(story.id),
              ),
            ),
            Positioned(
              bottom: 8,
              left: 8,
              child: GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => StoryVuesScreen(storyId: story.id)),
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.remove_red_eye, color: Colors.white, size: 14),
                      const SizedBox(width: 4),
                      Text(
                        '${story.vuesCount}',
                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _apercu(StoryItem story) {
    if (story.estTexte) {
      final valeur = int.tryParse((story.couleurFond ?? '#B35B28').replaceFirst('#', ''), radix: 16) ?? 0xB35B28;
      return Container(
        color: Color(0xFF000000 | valeur),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(12),
        child: Text(
          story.legende ?? '',
          maxLines: 6,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
        ),
      );
    }

    if (story.estVideo || story.mediaUrl.isEmpty) {
      return Container(color: Colors.black87);
    }

    return Image.network(
      story.mediaUrl,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Container(
        color: context.teinteMaboko,
        child: Icon(Icons.broken_image_outlined, color: context.bordureMaboko),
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
