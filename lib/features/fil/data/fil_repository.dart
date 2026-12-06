import '../../../core/network/api.dart';
import '../models/publication.dart';

class FilRepository {
  const FilRepository();

  Future<List<Publication>> publications({
    bool abonnements = false,
    int? artisanId,
    bool enregistres = false,
    String? type, // 'photos' ou 'videos' (onglets du profil public)
  }) async {
    final reponse = await api.get(
      '/posts',
      parametres: {
        if (abonnements) 'abonnements': '1',
        if (artisanId != null) 'artisan': '$artisanId',
        if (enregistres) 'enregistres': '1',
        if (type != null) 'type': type,
      },
    );

    return ((reponse['data'] as List?) ?? [])
        .map((p) => Publication.depuisJson(p as Map<String, dynamic>))
        .toList();
  }

  Future<bool> basculerEnregistrement(int postId) async {
    final reponse = await api.post('/posts/$postId/enregistrer');
    return reponse['enregistre'] as bool? ?? false;
  }

  Future<List<StoryItem>> stories() async {
    final reponse = await api.get('/stories');
    return ((reponse['data'] as List?) ?? [])
        .map((s) => StoryItem.depuisJson(s as Map<String, dynamic>))
        .toList();
  }

  Future<({bool aime, int likesCount})> basculerLike(int postId) async {
    final reponse = await api.post('/posts/$postId/like');
    return (
      aime: reponse['aime'] as bool? ?? false,
      likesCount: reponse['likesCount'] as int? ?? 0,
    );
  }

  Future<List<Commentaire>> commentaires(int postId) async {
    final reponse = await api.get('/posts/$postId/commentaires');
    return ((reponse['data'] as List?) ?? [])
        .map((c) => Commentaire.depuisJson(c as Map<String, dynamic>))
        .toList();
  }

  Future<Commentaire> commenter(int postId, String contenu) async {
    final reponse = await api.post('/posts/$postId/commentaires', corps: {'contenu': contenu});
    return Commentaire.depuisJson(reponse['commentaire'] as Map<String, dynamic>);
  }

  Future<void> publier({
    required String metier,
    required String description,
    required List<String> medias,
  }) async {
    await api.post('/posts', corps: {
      'artisan_category': metier,
      'description': description,
      'medias': medias,
    });
  }

  Future<void> supprimerPublication(int postId) => api.delete('/posts/$postId');

  /// Profil public façon Instagram (photo, bio, compteurs).
  Future<ProfilPublic> profilPublic(int utilisateurId) async {
    final reponse = await api.get('/profils/$utilisateurId');
    return ProfilPublic.depuisJson((reponse as Map<String, dynamic>)['data'] as Map<String, dynamic>);
  }

  /// Ajoute l'artisan (sa fiche) à « Mes artisans de confiance », ou l'en
  /// retire. Renvoie le nouvel état.
  Future<bool> basculerConfiance(int artisanId) async {
    final reponse = await api.post('/favoris/$artisanId');
    return (reponse as Map<String, dynamic>)['favori'] as bool? ?? false;
  }

  /// S'abonne à un membre, ou se désabonne. Renvoie le nouvel état.
  Future<bool> basculerSuivi(int utilisateurId) async {
    final reponse = await api.post('/suivre/$utilisateurId');
    return (reponse as Map<String, dynamic>)['abonne'] as bool? ?? false;
  }

  /// Publie une story. [media] est une chaîne base64 (`data:image/...` ou
  /// `data:video/...`), absente pour une story texte.
  Future<void> publierStory({
    TypeStory type = TypeStory.image,
    String? media,
    String? legende,
    String? couleurFond,
  }) async {
    await api.post('/stories', corps: {
      'type': type.name,
      if (media != null) 'media_url': media,
      if (legende != null && legende.trim().isNotEmpty) 'legende': legende.trim(),
      if (couleurFond != null) 'couleur_fond': couleurFond,
    });
  }

  /// Stories encore visibles de l'utilisateur connecté, avec leurs vues.
  Future<List<StoryItem>> mesStories({AuteurPublication? auteur}) async {
    final reponse = await api.get('/stories/me');
    return ((reponse['data'] as List?) ?? [])
        .map((s) => StoryItem.depuisJson(s as Map<String, dynamic>, auteur: auteur))
        .toList();
  }

  /// Signale que la story a été regardée (l'auteur ne se compte pas).
  Future<void> marquerVue(int storyId) => api.post('/stories/$storyId/vue');

  Future<void> supprimerStory(int storyId) => api.delete('/stories/$storyId');
}