import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../theme/maboko_theme.dart';

/// Poids maximal accepté par l'API pour une vidéo (12 Mo, environ 30 s).
const tailleMaxVideo = 12 * 1024 * 1024;

/// Vidéo choisie, prête à être envoyée à l'API.
class VideoChoisie {
  const VideoChoisie({required this.donnees, required this.octets});

  /// `data:video/mp4;base64,...`, forme attendue par l'API.
  final String donnees;
  final int octets;

  String get poidsLisible => '${(octets / (1024 * 1024)).toStringAsFixed(1)} Mo';
}

/// Filme ou choisit une courte vidéo (30 s maximum). Renvoie `null` si
/// l'utilisateur renonce, ou si la vidéo est trop lourde (il en est prévenu).
Future<VideoChoisie?> choisirVideo(BuildContext context) async {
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
  if (source == null || !context.mounted) return null;

  void informer(String message) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: MabokoCouleurs.danger),
    );
  }

  final XFile? fichier;
  try {
    fichier = await ImagePicker().pickVideo(source: source, maxDuration: const Duration(seconds: 30));
  } catch (_) {
    informer('Impossible d’ouvrir la caméra ou la galerie. Vérifiez les autorisations.');
    return null;
  }
  if (fichier == null) return null;

  final octets = await fichier.readAsBytes();
  if (octets.length > tailleMaxVideo) {
    informer('Vidéo trop lourde : 12 Mo maximum (environ 30 secondes).');
    return null;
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

  return VideoChoisie(donnees: 'data:$mime;base64,${base64Encode(octets)}', octets: octets.length);
}
