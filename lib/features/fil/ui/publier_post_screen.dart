import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/maboko_theme.dart';
import '../../../core/widgets/choix_photo.dart';
import '../../../core/widgets/choix_video.dart';
import '../data/fil_repository.dart';

/// Écran de création et partage d'une publication façon Instagram.
class PublierPostScreen extends StatefulWidget {
  const PublierPostScreen({super.key});

  @override
  State<PublierPostScreen> createState() => _PublierPostScreenState();
}

class _PublierPostScreenState extends State<PublierPostScreen> {
  static const _repository = FilRepository();
  static const _maxPhotos = 6;

  static const _categories = [
    'Partage client',
    'Inspiration',
    'Besoin de travaux',
    'Avis & retour',
    'Réalisation',
  ];

  final _formKey = GlobalKey<FormState>();
  final _descriptionCtrl = TextEditingController();
  /// Photos et vidéo (une seule) au format base64 `data:...`.
  final List<String> _photos = [];

  bool _estVideo(String media) => media.startsWith('data:video/');
  bool get _aUneVideo => _photos.any(_estVideo);
  String _categorie = _categories.first;
  bool _envoiEnCours = false;

  @override
  void dispose() {
    _descriptionCtrl.dispose();
    super.dispose();
  }

  Future<void> _ajouterDepuisGalerie() async {
    if (_photos.length >= _maxPhotos) {
      _informer('Maximum $_maxPhotos photos par publication.', MabokoCouleurs.accent);
      return;
    }

    try {
      final fichiers = await ImagePicker().pickMultiImage(
        maxWidth: 1400,
        imageQuality: 82,
      );
      if (fichiers.isEmpty || !mounted) return;

      final restantes = _maxPhotos - _photos.length;
      final selection = fichiers.take(restantes);

      final nouvelles = <String>[];
      for (final fichier in selection) {
        final octets = await fichier.readAsBytes();
        nouvelles.add('data:image/jpeg;base64,${base64Encode(octets)}');
      }

      if (!mounted) return;
      setState(() => _photos.addAll(nouvelles));
    } catch (_) {
      final photo = await choisirPhoto(context);
      if (photo != null && mounted) {
        setState(() => _photos.add(photo));
      }
    }
  }

  Future<void> _prendrePhoto() async {
    if (_photos.length >= _maxPhotos) {
      _informer('Maximum $_maxPhotos photos par publication.', MabokoCouleurs.accent);
      return;
    }

    final photo = await choisirPhoto(context);
    if (photo == null || !mounted) return;
    setState(() => _photos.add(photo));
  }

  Future<void> _ajouterVideo() async {
    if (_aUneVideo) {
      _informer('Une seule vidéo par publication.', MabokoCouleurs.accent);
      return;
    }
    if (_photos.length >= _maxPhotos) {
      _informer('Maximum $_maxPhotos médias par publication.', MabokoCouleurs.accent);
      return;
    }

    final video = await choisirVideo(context);
    if (video == null || !mounted) return;
    setState(() => _photos.add(video.donnees));
  }

  Future<void> _publier() async {
    if (_photos.isEmpty) {
      _informer('Ajoutez au moins une photo ou une vidéo pour publier.', MabokoCouleurs.danger);
      return;
    }

    if (!_formKey.currentState!.validate()) return;

    setState(() => _envoiEnCours = true);

    try {
      await _repository.publier(
        metier: _categorie,
        description: _descriptionCtrl.text.trim(),
        medias: _photos,
      );

      if (!mounted) return;
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _envoiEnCours = false);
      _informer(e.message, MabokoCouleurs.danger);
    }
  }

  void _informer(String message, Color couleur) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: couleur),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.fondMaboko,
      appBar: AppBar(
        title: const Text('Nouvelle publication'),
        backgroundColor: MabokoCouleurs.secondaire,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          TextButton(
            onPressed: _envoiEnCours ? null : _publier,
            child: _envoiEnCours
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                  )
                : const Text(
                    'Partager',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _sectionPhotos(),
            const SizedBox(height: 18),
            const Text(
              'Légende',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _descriptionCtrl,
              maxLines: 4,
              maxLength: 2000,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: 'Écrivez une légende, décrivez votre photo ou votre projet…',
                filled: true,
                fillColor: context.surfaceMaboko,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: context.bordureMaboko),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: context.bordureMaboko),
                ),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Ajoutez une description pour votre publication.' : null,
            ),
            const SizedBox(height: 14),
            const Text(
              'Thème du post',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _categories.map((cat) {
                final actif = _categorie == cat;
                return ChoiceChip(
                  label: Text(cat),
                  selected: actif,
                  onSelected: (_) => setState(() => _categorie = cat),
                  selectedColor: MabokoCouleurs.secondaire.withValues(alpha: 0.16),
                  labelStyle: TextStyle(
                    fontSize: 12.5,
                    fontWeight: actif ? FontWeight.bold : FontWeight.normal,
                    color: actif ? MabokoCouleurs.secondaire : null,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 26),
            SizedBox(
              height: 52,
              child: ElevatedButton.icon(
                onPressed: _envoiEnCours ? null : _publier,
                icon: _envoiEnCours
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                      )
                    : const Icon(Icons.send_rounded),
                label: Text(
                  _envoiEnCours ? 'Publication en cours…' : 'Publier sur le fil',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: MabokoCouleurs.secondaire,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionPhotos() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.surfaceMaboko,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.bordureMaboko),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.photo_library_outlined, color: MabokoCouleurs.secondaire, size: 20),
              const SizedBox(width: 8),
              Text(
                'Photos et vidéo (${_photos.length}/$_maxPhotos)',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_photos.isEmpty)
            GestureDetector(
              onTap: _ajouterDepuisGalerie,
              child: Container(
                height: 180,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: context.fondMaboko,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: context.bordureMaboko),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.add_photo_alternate_outlined,
                        size: 48, color: MabokoCouleurs.secondaire),
                    const SizedBox(height: 10),
                    const Text(
                      'Sélectionner des photos',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Jusqu’à $_maxPhotos photos, dont une vidéo de 30 s',
                      style: TextStyle(fontSize: 12, color: context.texteSecondaireMaboko),
                    ),
                  ],
                ),
              ),
            )
          else
            SizedBox(
              height: 130,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _photos.length + (_photos.length < _maxPhotos ? 1 : 0),
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, i) {
                  if (i == _photos.length) {
                    return GestureDetector(
                      onTap: _ajouterDepuisGalerie,
                      child: Container(
                        width: 110,
                        decoration: BoxDecoration(
                          color: context.fondMaboko,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: context.bordureMaboko),
                        ),
                        child: const Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.add_rounded, size: 32, color: MabokoCouleurs.secondaire),
                            SizedBox(height: 4),
                            Text('Ajouter', style: TextStyle(fontSize: 12)),
                          ],
                        ),
                      ),
                    );
                  }

                  final media = _photos[i];
                  return Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: _estVideo(media)
                            ? Container(
                                width: 130,
                                height: 130,
                                color: Colors.black87,
                                child: const Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: 38),
                                    SizedBox(height: 6),
                                    Text('Vidéo', style: TextStyle(color: Colors.white, fontSize: 12)),
                                  ],
                                ),
                              )
                            : Image.memory(
                                base64Decode(media.split(',').last),
                                width: 130,
                                height: 130,
                                fit: BoxFit.cover,
                              ),
                      ),
                      Positioned(
                        top: 4,
                        right: 4,
                        child: GestureDetector(
                          onTap: () => setState(() => _photos.removeAt(i)),
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(
                              color: Colors.black54,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.close, color: Colors.white, size: 15),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _photos.length >= _maxPhotos ? null : _ajouterDepuisGalerie,
                  icon: const Icon(Icons.photo_library_rounded, size: 18),
                  label: const Text('Galerie'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _photos.length >= _maxPhotos ? null : _prendrePhoto,
                  icon: const Icon(Icons.photo_camera_rounded, size: 18),
                  label: const Text('Appareil'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _photos.length >= _maxPhotos || _aUneVideo ? null : _ajouterVideo,
                  icon: const Icon(Icons.videocam_rounded, size: 18),
                  label: const Text('Vidéo'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}