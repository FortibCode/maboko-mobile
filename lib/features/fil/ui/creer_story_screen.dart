import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/maboko_theme.dart';
import '../../../core/widgets/choix_photo.dart';
import '../data/fil_repository.dart';
import '../models/publication.dart';

/// Création d'une story, comme sur Instagram : un texte sur fond coloré,
/// une photo ou une courte vidéo, visible 24 heures.
///
/// Renvoie `true` quand la story est publiée.
class CreerStoryScreen extends StatefulWidget {
  const CreerStoryScreen({super.key, this.typeInitial = TypeStory.texte});

  final TypeStory typeInitial;

  @override
  State<CreerStoryScreen> createState() => _CreerStoryScreenState();
}

class _CreerStoryScreenState extends State<CreerStoryScreen> {
  static const _repository = FilRepository();

  /// Poids maximal accepté par l'API pour une vidéo (12 Mo).
  static const _tailleMaxVideo = 12 * 1024 * 1024;

  static const _couleurs = <String>[
    '#B35B28', // terre Maboko
    '#2E7D32', // vert
    '#1565C0', // bleu
    '#6A1B9A', // violet
    '#C62828', // rouge
    '#F9A825', // jaune
    '#00838F', // turquoise
    '#212121', // noir
  ];

  late TypeStory _type = widget.typeInitial;
  final _texte = TextEditingController();
  final _legende = TextEditingController();
  String _couleur = _couleurs.first;

  String? _photo; // data:image/jpeg;base64,...
  String? _video; // data:video/...;base64,...
  int _poidsVideo = 0;

  bool _envoi = false;

  @override
  void dispose() {
    _texte.dispose();
    _legende.dispose();
    super.dispose();
  }

  static Color couleurDepuisHex(String? hex) {
    final valeur = int.tryParse((hex ?? '#B35B28').replaceFirst('#', ''), radix: 16) ?? 0xB35B28;
    return Color(0xFF000000 | valeur);
  }

  Future<void> _choisirType(TypeStory type) async {
    setState(() => _type = type);
    if (type == TypeStory.image && _photo == null) await _choisirPhoto();
    if (type == TypeStory.video && _video == null) await _choisirVideo();
  }

  Future<void> _choisirPhoto() async {
    final photo = await choisirPhoto(context, largeurMax: 1440);
    if (photo == null || !mounted) return;
    setState(() => _photo = photo);
  }

  Future<void> _choisirVideo() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: context.surfaceMaboko,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            ListTile(
              leading: const Icon(Icons.videocam_rounded, color: MabokoCouleurs.secondaire),
              title: const Text('Filmer une vidéo'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.video_library_rounded, color: MabokoCouleurs.secondaire),
              title: const Text('Choisir dans la galerie'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (source == null) return;

    final XFile? fichier;
    try {
      fichier = await ImagePicker().pickVideo(
        source: source,
        maxDuration: const Duration(seconds: 30),
      );
    } catch (_) {
      _informer('Impossible d’ouvrir la caméra ou la galerie. Vérifiez les autorisations.', erreur: true);
      return;
    }
    if (fichier == null) return;

    final Uint8List octets = await fichier.readAsBytes();
    if (octets.length > _tailleMaxVideo) {
      _informer('Vidéo trop lourde : 12 Mo maximum (environ 30 secondes).', erreur: true);
      return;
    }

    final nom = fichier.name.toLowerCase();
    final mime = fichier.mimeType ??
        (nom.endsWith('.mov')
            ? 'video/quicktime'
            : nom.endsWith('.webm')
                ? 'video/webm'
                : nom.endsWith('.3gp')
                    ? 'video/3gpp'
                    : 'video/mp4');

    if (!mounted) return;
    setState(() {
      _video = 'data:$mime;base64,${base64Encode(octets)}';
      _poidsVideo = octets.length;
    });
  }

  bool get _pret => switch (_type) {
        TypeStory.texte => _texte.text.trim().isNotEmpty,
        TypeStory.image => _photo != null,
        TypeStory.video => _video != null,
      };

  Future<void> _publier() async {
    if (!_pret || _envoi) return;
    setState(() => _envoi = true);

    try {
      await _repository.publierStory(
        type: _type,
        media: switch (_type) {
          TypeStory.image => _photo,
          TypeStory.video => _video,
          TypeStory.texte => null,
        },
        legende: _type == TypeStory.texte ? _texte.text : _legende.text,
        couleurFond: _type == TypeStory.texte ? _couleur : null,
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _envoi = false);
      _informer(e.message, erreur: true);
    }
  }

  void _informer(String message, {bool erreur = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: erreur ? MabokoCouleurs.danger : MabokoCouleurs.succes,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fond = _type == TypeStory.texte ? couleurDepuisHex(_couleur) : Colors.black;

    return Scaffold(
      backgroundColor: fond,
      body: SafeArea(
        child: Column(
          children: [
            _barreHaut(),
            Expanded(child: _apercu()),
            if (_type != TypeStory.texte && (_photo != null || _video != null)) _champLegende(),
            if (_type == TypeStory.texte) _palette(),
            _selecteurType(),
          ],
        ),
      ),
    );
  }

  Widget _barreHaut() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.close_rounded, color: Colors.white, size: 28),
            tooltip: 'Fermer',
            onPressed: () => Navigator.pop(context, false),
          ),
          const Text(
            'Nouvelle story',
            style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const Spacer(),
          FilledButton.icon(
            onPressed: _pret && !_envoi ? _publier : null,
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: MabokoCouleurs.secondaire,
              disabledBackgroundColor: Colors.white24,
              disabledForegroundColor: Colors.white54,
            ),
            icon: _envoi
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: MabokoCouleurs.secondaire),
                  )
                : const Icon(Icons.send_rounded, size: 18),
            label: Text(_envoi ? 'Envoi…' : 'Publier'),
          ),
        ],
      ),
    );
  }

  Widget _apercu() {
    switch (_type) {
      case TypeStory.texte:
        return Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: TextField(
              controller: _texte,
              autofocus: true,
              maxLength: 500,
              maxLines: null,
              textAlign: TextAlign.center,
              cursorColor: Colors.white,
              onChanged: (_) => setState(() {}),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 28,
                fontWeight: FontWeight.bold,
                height: 1.3,
              ),
              decoration: const InputDecoration(
                border: InputBorder.none,
                counterStyle: TextStyle(color: Colors.white70),
                hintText: 'Écrivez quelque chose…',
                hintStyle: TextStyle(color: Colors.white60, fontSize: 26),
              ),
            ),
          ),
        );

      case TypeStory.image:
        if (_photo == null) {
          return _invitation(Icons.add_photo_alternate_rounded, 'Choisir une photo', _choisirPhoto);
        }
        return GestureDetector(
          onTap: _choisirPhoto,
          child: Image.memory(
            base64Decode(_photo!.split(',').last),
            fit: BoxFit.contain,
            width: double.infinity,
          ),
        );

      case TypeStory.video:
        if (_video == null) {
          return _invitation(Icons.video_call_rounded, 'Choisir une vidéo (30 s max)', _choisirVideo);
        }
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.movie_rounded, color: Colors.white, size: 80),
              const SizedBox(height: 12),
              Text(
                'Vidéo prête · ${(_poidsVideo / (1024 * 1024)).toStringAsFixed(1)} Mo',
                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: _choisirVideo,
                icon: const Icon(Icons.swap_horiz_rounded, color: Colors.white70),
                label: const Text('Changer de vidéo', style: TextStyle(color: Colors.white70)),
              ),
            ],
          ),
        );
    }
  }

  Widget _invitation(IconData icone, String libelle, VoidCallback onTap) {
    return Center(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
          decoration: BoxDecoration(
            border: Border.all(color: Colors.white38, width: 1.5),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icone, color: Colors.white, size: 54),
              const SizedBox(height: 10),
              Text(libelle, style: const TextStyle(color: Colors.white, fontSize: 15)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _champLegende() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: TextField(
        controller: _legende,
        maxLength: 500,
        style: const TextStyle(color: Colors.white),
        cursorColor: Colors.white,
        decoration: InputDecoration(
          hintText: 'Ajouter une légende…',
          hintStyle: const TextStyle(color: Colors.white60),
          counterStyle: const TextStyle(color: Colors.white54),
          filled: true,
          fillColor: Colors.white12,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(24),
            borderSide: BorderSide.none,
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        ),
      ),
    );
  }

  Widget _palette() {
    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: _couleurs.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (_, i) {
          final hex = _couleurs[i];
          final choisie = hex == _couleur;
          return GestureDetector(
            onTap: () => setState(() => _couleur = hex),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: couleurDepuisHex(hex),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: choisie ? 3 : 1.5),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _selecteurType() {
    Widget onglet(TypeStory type, IconData icone, String libelle) {
      final actif = _type == type;
      return Expanded(
        child: InkWell(
          onTap: _envoi ? null : () => _choisirType(type),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              children: [
                Icon(icone, color: actif ? Colors.white : Colors.white54),
                const SizedBox(height: 4),
                Text(
                  libelle,
                  style: TextStyle(
                    color: actif ? Colors.white : Colors.white54,
                    fontWeight: actif ? FontWeight.bold : FontWeight.normal,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      color: Colors.black26,
      child: Row(
        children: [
          onglet(TypeStory.texte, Icons.text_fields_rounded, 'Texte'),
          onglet(TypeStory.image, Icons.photo_camera_rounded, 'Photo'),
          onglet(TypeStory.video, Icons.videocam_rounded, 'Vidéo'),
        ],
      ),
    );
  }
}
