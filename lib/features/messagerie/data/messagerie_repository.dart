import '../../../core/network/api.dart';
import '../models/conversation.dart';

class MessagerieRepository {
  const MessagerieRepository();

  Future<List<Conversation>> conversations() async {
    final reponse = await api.get('/conversations');

    return ((reponse['data'] as List?) ?? [])
        .map((c) => Conversation.depuisJson(c as Map<String, dynamic>))
        .toList();
  }

  /// Ouvre le fil avec un interlocuteur, ou récupère l'existant.
  Future<Conversation> ouvrir({int? interlocuteurId, int? demandeId}) async {
    final reponse = await api.post('/conversations', corps: {
      if (interlocuteurId != null) 'interlocuteur_id': interlocuteurId,
      if (demandeId != null) 'demande_id': demandeId,
    });

    return Conversation.depuisJson(reponse['conversation'] as Map<String, dynamic>);
  }

  Future<Conversation> support() async {
    final reponse = await api.get('/conversations/support');

    return Conversation.depuisJson(reponse['conversation'] as Map<String, dynamic>);
  }

  /// Messages du plus récent au plus ancien, comme les renvoie l'API.
  Future<List<MessageChat>> messages(int conversationId) async {
    final reponse = await api.get('/conversations/$conversationId/messages');

    return ((reponse['data'] as List?) ?? [])
        .map((m) => MessageChat.depuisJson(m as Map<String, dynamic>))
        .toList();
  }

  /// Envoi d'un message texte, d'une photo, ou des deux.
  Future<MessageChat> envoyer(
    int conversationId,
    String contenu, {
    String? media,
  }) async {
    final reponse = await api.post(
      '/conversations/$conversationId/messages',
      corps: {
        if (contenu.isNotEmpty) 'contenu': contenu,
        if (media != null) 'media': media,
        if (media != null) 'type_media': 'image',
      },
    );

    return MessageChat.depuisJson(reponse['donnees'] as Map<String, dynamic>);
  }

  /// Envoi d'un message vocal.
  ///
  /// Le fichier audio est encodé en base64 côté mobile, comme les photos.
  /// Le serveur le décode et le stocke sur son disque.
  Future<MessageChat> envoyerAudio(
    int conversationId,
    String audioBase64,
  ) async {
    final reponse = await api.post(
      '/conversations/$conversationId/messages',
      corps: {
        'media': audioBase64,
        'type_media': 'audio',
      },
    );

    return MessageChat.depuisJson(reponse['donnees'] as Map<String, dynamic>);
  }

  /// Envoi d'un document (PDF, Word, Excel...) encodé en base64.
  Future<MessageChat> envoyerFichier(
    int conversationId,
    String fichierBase64,
    String nomFichier, {
    String? contenu,
  }) async {
    final reponse = await api.post(
      '/conversations/$conversationId/messages',
      corps: {
        'media': fichierBase64,
        'type_media': 'fichier',
        'nom_fichier': nomFichier,
        if (contenu != null && contenu.isNotEmpty) 'contenu': contenu,
      },
    );

    return MessageChat.depuisJson(reponse['donnees'] as Map<String, dynamic>);
  }

  Future<void> marquerLu(int conversationId) async {
    await api.post('/conversations/$conversationId/lu');
  }
}