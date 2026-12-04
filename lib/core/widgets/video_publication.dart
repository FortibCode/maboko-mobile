import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../theme/maboko_theme.dart';

/// Vidéo d'une publication, lue sur place comme dans un fil Instagram.
///
/// Rien n'est téléchargé tant qu'on ne touche pas la vidéo : sur une
/// connexion mobile, charger toutes les vidéos du fil coûterait cher.
/// Toucher lance la lecture, toucher de nouveau la met en pause.
class VideoPublication extends StatefulWidget {
  const VideoPublication({super.key, required this.url, this.hauteur = 320});

  final String url;
  final double hauteur;

  @override
  State<VideoPublication> createState() => _VideoPublicationState();
}

class _VideoPublicationState extends State<VideoPublication> {
  VideoPlayerController? _controleur;
  bool _chargement = false;
  bool _erreur = false;
  bool _muet = false;

  @override
  void dispose() {
    _controleur?.dispose();
    super.dispose();
  }

  Future<void> _basculer() async {
    final controleur = _controleur;

    if (controleur == null) {
      setState(() => _chargement = true);
      final nouveau = VideoPlayerController.networkUrl(Uri.parse(widget.url));
      try {
        await nouveau.initialize();
        await nouveau.setLooping(true);
        if (!mounted) {
          await nouveau.dispose();
          return;
        }
        nouveau.addListener(_rafraichir);
        setState(() {
          _controleur = nouveau;
          _chargement = false;
        });
        await nouveau.play();
      } catch (_) {
        await nouveau.dispose();
        if (mounted) {
          setState(() {
            _chargement = false;
            _erreur = true;
          });
        }
      }
      return;
    }

    controleur.value.isPlaying ? await controleur.pause() : await controleur.play();
  }

  void _rafraichir() {
    if (mounted) setState(() {});
  }

  Future<void> _basculerSon() async {
    final controleur = _controleur;
    if (controleur == null) return;
    setState(() => _muet = !_muet);
    await controleur.setVolume(_muet ? 0 : 1);
  }

  @override
  Widget build(BuildContext context) {
    final controleur = _controleur;
    final enLecture = controleur?.value.isPlaying ?? false;

    return GestureDetector(
      onTap: _erreur ? null : _basculer,
      child: Container(
        height: widget.hauteur,
        width: double.infinity,
        color: Colors.black,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (controleur != null && controleur.value.isInitialized)
              Center(
                child: AspectRatio(
                  aspectRatio: controleur.value.aspectRatio,
                  child: VideoPlayer(controleur),
                ),
              ),
            if (_erreur)
              const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.videocam_off_outlined, color: Colors.white54, size: 42),
                  SizedBox(height: 6),
                  Text('Vidéo indisponible', style: TextStyle(color: Colors.white54)),
                ],
              )
            else if (_chargement)
              const CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5)
            else if (!enLecture)
              Container(
                padding: const EdgeInsets.all(10),
                decoration: const BoxDecoration(color: Colors.black45, shape: BoxShape.circle),
                child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 46),
              ),
            if (controleur != null)
              Positioned(
                right: 10,
                bottom: 10,
                child: GestureDetector(
                  onTap: _basculerSon,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                    child: Icon(
                      _muet ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                ),
              ),
            if (controleur != null && controleur.value.isInitialized)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: VideoProgressIndicator(
                  controleur,
                  allowScrubbing: true,
                  colors: const VideoProgressColors(
                    playedColor: MabokoCouleurs.accent,
                    bufferedColor: Colors.white24,
                    backgroundColor: Colors.white10,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
