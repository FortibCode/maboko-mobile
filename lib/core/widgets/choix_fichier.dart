import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../theme/maboko_theme.dart';

/// Poids maximal accepté par l'API pour un document (10 Mo).
const tailleMaxFichier = 10 * 1024 * 1024;

/// Document choisi, prêt à être envoyé dans la messagerie.
class FichierChoisi {
  const FichierChoisi({required this.nom, required this.donnees, required this.octets});

  final String nom;

  /// `data:<mime>;base64,...`, forme attendue par l'API.
  final String donnees;
  final int octets;
}

/// Types acceptés par le serveur (MediaService::TYPES_FICHIERS_AUTORISES).
const _mimes = <String, String>{
  'pdf': 'application/pdf',
  'doc': 'application/msword',
  'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  'xls': 'application/vnd.ms-excel',
  'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  'ppt': 'application/vnd.ms-powerpoint',
  'pptx': 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
  'txt': 'text/plain',
  'csv': 'text/csv',
  'zip': 'application/zip',
};

/// Ouvre le sélecteur de documents du téléphone (PDF, Word, Excel,
/// PowerPoint, texte, CSV, ZIP). Renvoie `null` si l'utilisateur renonce ou
/// si le fichier est refusé (il en est prévenu).
Future<FichierChoisi?> choisirFichier(BuildContext context) async {
  void informer(String message) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: MabokoCouleurs.danger),
    );
  }

  final FilePickerResult? resultat;
  try {
    resultat = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: _mimes.keys.toList(),
      withData: true,
    );
  } catch (_) {
    informer('Impossible d’ouvrir vos fichiers. Vérifiez les autorisations.');
    return null;
  }

  final fichier = resultat?.files.single;
  if (fichier == null) return null;

  final octets = fichier.bytes;
  if (octets == null) {
    informer('Ce fichier n’a pas pu être lu.');
    return null;
  }
  if (octets.length > tailleMaxFichier) {
    informer('Fichier trop lourd : 10 Mo maximum.');
    return null;
  }

  final extension = (fichier.extension ?? '').toLowerCase();
  final mime = _mimes[extension];
  if (mime == null) {
    informer('Format accepté : PDF, Word, Excel, PowerPoint, TXT, CSV ou ZIP.');
    return null;
  }

  return FichierChoisi(
    nom: fichier.name,
    donnees: 'data:$mime;base64,${base64Encode(octets)}',
    octets: octets.length,
  );
}
