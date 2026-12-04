import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/maboko_theme.dart';
import '../../artisans/ui/mes_stories_screen.dart';
import '../data/fil_repository.dart';
import '../models/publication.dart';
import 'creer_story_screen.dart';
import 'profil_public_screen.dart';

/// Lecteur de stories plein écran, comme sur Instagram.
///
/// - barres de progression en haut, une par story de l'auteur ;
/// - appui à droite : story suivante, à gauche : précédente ;
/// - appui maintenu : pause ; glisser vers le bas : fermer ;
/// - glisser horizontalement : auteur suivant ou précédent ;
/// - toucher le nom : ouvrir le profil de l'auteur.
///
/// Les stories regardées sont marquées `dejaVue` en place : l'écran appelant
/// n'a qu'à se reconstruire pour griser les cercles.
class LecteurStoriesScreen extends StatefulWidget {
  const LecteurStoriesScreen({
    super.key,
    required this.groupes,
    this.groupeDepart = 0,
    this.monId,
  });

  final List<GroupeStories> groupes;
  final int groupeDepart;

  /// Identifiant de l'utilisateur connecté : ses propres stories montrent
  /// le nombre de vues et un bouton de suppression.
  final int? monId;

  static Future<void> ouvrir(
    BuildContext context, {
    required List<GroupeStories> groupes,
    int groupeDepart = 0,
    int? monId,
  }) {
    return Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (_, __, ___) => LecteurStoriesScreen(
          groupes: groupes,
          groupeDepart: groupeDepart,
          monId: monId,
        ),
        transitionsBuilder: (_, animation, __, enfant) =>
            FadeTransition(opacity: animation, child: enfant),
      ),
    );
  }

  @override
  State<LecteurStoriesScreen> createState() => _LecteurStoriesScreenState();
}

class _LecteurStoriesScreenState extends State<LecteurStoriesScreen> {
  late final PageController _pages = PageController(initialPage: widget.groupeDepart);
  late int _groupe = widget.groupeDepart;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _groupeSuivant() {
    if (_groupe < widget.groupes.length - 1) {
      _pages.nextPage(duration: const Duration(milliseconds: 280), curve: Curves.easeOut);
    } else {
      Navigator.pop(context);
    }
  }

  /// Renvoie vrai si l'on est passé à l'auteur précédent.
  bool _groupePrecedent() {
    if (_groupe == 0) return false;
    _pages.previousPage(duration: const Duration(milliseconds: 280), curve: Curves.easeOut);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onVerticalDragEnd: (details) {
          if ((details.primaryVelocity ?? 0) > 300) Navigator.pop(context);
        },
        child: PageView.builder(
          controller: _pages,
          itemCount: widget.groupes.length,
          onPageChanged: (i) => setState(() => _groupe = i),
          itemBuilder: (_, i) => _PageGroupe(
            key: ValueKey(widget.groupes[i].auteur.id),
            groupe: widget.groupes[i],
            active: i == _groupe,
            estMoi: widget.monId != null && widget.groupes[i].auteur.id == widget.monId,
            onTermine: _groupeSuivant,
            onAvantPremiere: _groupePrecedent,
          ),
        ),
      ),
    );
  }
}

class _PageGroupe extends StatefulWidget {
  const _PageGroupe({
    super.key,
    required this.groupe,
    required this.active,
    required this.estMoi,
    required this.onTermine,
    required this.onAvantPremiere,
  });

  final GroupeStories groupe;
  final bool active;
  final bool estMoi;
  final VoidCallback onTermine;
  final bool Function() onAvantPremiere;

  @override
  State<_PageGroupe> createState() => _PageGroupeState();
}

class _PageGroupeState extends State<_PageGroupe> with SingleTickerProviderStateMixin {
  static const _repository = FilRepository();
  static const _dureeFixe = Duration(seconds: 6);

  late final AnimationController _progression = AnimationController(vsync: this)
    ..addStatusListener((statut) {
      if (statut == AnimationStatus.completed) _suivante();
    });

  VideoPlayerController? _video;
  late int _index = _premiereNonVue();
  bool _enPause = false;

  List<StoryItem> get _stories => widget.groupe.stories;
  StoryItem get _story => _stories[_index];

  /// Comme Instagram : on reprend à la première story pas encore vue.
  int _premiereNonVue() {
    final i = widget.groupe.stories.indexWhere((s) => !s.dejaVue);
    return i < 0 ? 0 : i;
  }

  @override
  void initState() {
    super.initState();
    if (widget.active) _demarrer();
  }

  @override
  void didUpdateWidget(covariant _PageGroupe ancien) {
    super.didUpdateWidget(ancien);
    if (widget.active && !ancien.active) _demarrer();
    if (!widget.active && ancien.active) {
      _progression.stop();
      _video?.pause();
    }
  }

  @override
  void dispose() {
    _progression.dispose();
    _video?.dispose();
    super.dispose();
  }

  Future<void> _demarrer() async {
    _progression
      ..stop()
      ..reset();
    final ancienne = _video;
    _video = null;
    await ancienne?.dispose();

    final story = _story;
    _marquerVue(story);

    if (story.estVideo && story.mediaUrl.isNotEmpty) {
      final video = VideoPlayerController.networkUrl(Uri.parse(story.mediaUrl));
      _video = video;
      if (mounted) setState(() {});
      try {
        await video.initialize();
      } catch (_) {
        // Vidéo illisible : on la montre quelques secondes puis on passe.
        if (!mounted || _video != video) return;
        _progression.duration = _dureeFixe;
        if (!_enPause) _progression.forward();
        setState(() {});
        return;
      }
      if (!mounted || _video != video) return;
      _progression.duration = video.value.duration > Duration.zero ? video.value.duration : _dureeFixe;
      setState(() {});
      if (!_enPause && widget.active) {
        await video.play();
        _progression.forward();
      }
    } else {
      _progression.duration = _dureeFixe;
      if (mounted) setState(() {});
      if (!_enPause && widget.active) _progression.forward();
    }
  }

  void _marquerVue(StoryItem story) {
    if (widget.estMoi || story.dejaVue) return;
    story.dejaVue = true;
    // Sans attendre : la vue est un détail, elle ne doit pas freiner la lecture.
    _repository.marquerVue(story.id).catchError((_) {});
  }

  void _suivante() {
    if (_index < _stories.length - 1) {
      setState(() => _index++);
      _demarrer();
    } else {
      widget.onTermine();
    }
  }

  void _precedente() {
    if (_index > 0) {
      setState(() => _index--);
      _demarrer();
    } else if (!widget.onAvantPremiere()) {
      // Premier auteur : on relance simplement la story en cours.
      _demarrer();
    }
  }

  void _pause() {
    _enPause = true;
    _progression.stop();
    _video?.pause();
  }

  void _reprendre() {
    _enPause = false;
    if (!widget.active) return;
    _progression.forward();
    _video?.play();
  }

  void _ouvrirProfil() {
    _pause();
    final auteur = widget.groupe.auteur;
    final page = ProfilPublicScreen(auteur: auteur, estMonProfil: widget.estMoi);
    Navigator.push(context, MaterialPageRoute(builder: (_) => page)).then((_) {
      if (mounted) _reprendre();
    });
  }

  Future<void> _voirVues() async {
    _pause();
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => StoryVuesScreen(storyId: _story.id)),
    );
    if (mounted) _reprendre();
  }

  Future<void> _supprimer() async {
    _pause();
    final confirme = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer cette story ?'),
        content: const Text('Elle disparaîtra immédiatement pour tout le monde.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Supprimer', style: TextStyle(color: MabokoCouleurs.danger)),
          ),
        ],
      ),
    );
    if (confirme != true) {
      if (mounted) _reprendre();
      return;
    }

    try {
      await _repository.supprimerStory(_story.id);
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: MabokoCouleurs.danger),
      );
      _reprendre();
      return;
    }
    if (!mounted) return;

    setState(() => _stories.removeAt(_index));
    if (_stories.isEmpty) {
      Navigator.pop(context);
      return;
    }
    if (_index >= _stories.length) _index = _stories.length - 1;
    _enPause = false;
    _demarrer();
  }

  @override
  Widget build(BuildContext context) {
    if (_stories.isEmpty) return const SizedBox.shrink();

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (details) {
        final largeur = MediaQuery.of(context).size.width;
        if (details.globalPosition.dx < largeur / 3) {
          _precedente();
        } else {
          _suivante();
        }
      },
      onLongPressStart: (_) => _pause(),
      onLongPressEnd: (_) => _reprendre(),
      child: Stack(
        fit: StackFit.expand,
        children: [
          _contenu(),
          // Dégradé pour garder l'en-tête lisible sur une photo claire.
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 140,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.black54, Colors.transparent],
                ),
              ),
            ),
          ),
          SafeArea(child: _entete()),
          if (!_story.estTexte && (_story.legende?.isNotEmpty ?? false))
            Positioned(left: 0, right: 0, bottom: widget.estMoi ? 70 : 24, child: _legende()),
          if (widget.estMoi) Positioned(left: 0, right: 0, bottom: 0, child: SafeArea(child: _barreAuteur())),
        ],
      ),
    );
  }

  Widget _contenu() {
    final story = _story;

    if (story.estTexte) {
      return Container(
        color: _CouleurStory.depuisHex(story.couleurFond),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Text(
          story.legende ?? '',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold, height: 1.3),
        ),
      );
    }

    if (story.estVideo) {
      final video = _video;
      if (video == null || !video.value.isInitialized) {
        return const Center(child: CircularProgressIndicator(color: Colors.white));
      }
      return Center(
        child: AspectRatio(aspectRatio: video.value.aspectRatio, child: VideoPlayer(video)),
      );
    }

    if (story.mediaUrl.isEmpty) {
      return const Center(child: Icon(Icons.broken_image_outlined, color: Colors.white54, size: 60));
    }

    return Image.network(
      story.mediaUrl,
      fit: BoxFit.contain,
      loadingBuilder: (_, enfant, progression) {
        if (progression == null) return enfant;
        return const Center(child: CircularProgressIndicator(color: Colors.white));
      },
      errorBuilder: (_, __, ___) =>
          const Center(child: Icon(Icons.broken_image_outlined, color: Colors.white54, size: 60)),
    );
  }

  Widget _entete() {
    final auteur = widget.groupe.auteur;

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 4, 0),
      child: Column(
        children: [
          Row(
            children: [
              for (var i = 0; i < _stories.length; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: AnimatedBuilder(
                        animation: _progression,
                        builder: (_, __) => LinearProgressIndicator(
                          minHeight: 2.5,
                          backgroundColor: Colors.white30,
                          valueColor: const AlwaysStoppedAnimation(Colors.white),
                          value: i < _index ? 1 : (i == _index ? _progression.value : 0),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: _ouvrirProfil,
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 17,
                        backgroundColor: Colors.white24,
                        backgroundImage:
                            auteur.avatarUrl?.isNotEmpty == true ? NetworkImage(auteur.avatarUrl!) : null,
                        child: auteur.avatarUrl?.isNotEmpty == true
                            ? null
                            : const Icon(Icons.person, color: Colors.white, size: 18),
                      ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          widget.estMoi ? 'Ma story' : auteur.nomComplet,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _depuis(_story.publieLe),
                        style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded, color: Colors.white),
                tooltip: 'Fermer',
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _legende() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(14)),
      child: Text(
        _story.legende!,
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.35),
      ),
    );
  }

  Widget _barreAuteur() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Row(
        children: [
          TextButton.icon(
            onPressed: _voirVues,
            icon: const Icon(Icons.remove_red_eye_outlined, color: Colors.white),
            label: Text(
              '${_story.vuesCount} vue${_story.vuesCount > 1 ? 's' : ''}',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
            ),
          ),
          const Spacer(),
          IconButton(
            tooltip: 'Ajouter une story',
            icon: const Icon(Icons.add_circle_outline_rounded, color: Colors.white),
            onPressed: () async {
              _pause();
              await Navigator.push<bool>(
                context,
                MaterialPageRoute(builder: (_) => const CreerStoryScreen()),
              );
              if (mounted) _reprendre();
            },
          ),
          IconButton(
            tooltip: 'Supprimer cette story',
            icon: const Icon(Icons.delete_outline_rounded, color: Colors.white),
            onPressed: _supprimer,
          ),
        ],
      ),
    );
  }

  static String _depuis(DateTime? date) {
    if (date == null) return '';
    final ecart = DateTime.now().difference(date.toLocal());
    if (ecart.inMinutes < 1) return 'à l’instant';
    if (ecart.inMinutes < 60) return '${ecart.inMinutes} min';
    return '${ecart.inHours} h';
  }
}

/// Conversion `#RRGGBB` → [Color], partagée avec l'écran de création.
abstract final class _CouleurStory {
  static Color depuisHex(String? hex) {
    final valeur = int.tryParse((hex ?? '#B35B28').replaceFirst('#', ''), radix: 16) ?? 0xB35B28;
    return Color(0xFF000000 | valeur);
  }
}
