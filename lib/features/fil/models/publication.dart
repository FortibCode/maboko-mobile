import '../../boutiques/models/boutique.dart';

/// Auteur d'une publication ou d'une story.
class AuteurPublication {
  const AuteurPublication({
    required this.id,
    required this.nomComplet,
    this.artisanId,
    this.role,
    this.avatarUrl,
    this.metier,
    this.matricule, // 👈 Ajout du matricule
  });

  final int id;
  final int? artisanId;
  final String? role;
  final String nomComplet;
  final String? avatarUrl;
  final String? metier;
  final String? matricule; // 👈 Ajout du matricule

  bool get estBoutique => role == 'boutique';

  factory AuteurPublication.depuisJson(Map<String, dynamic>? json) => AuteurPublication(
        id: json?['id'] as int? ?? 0,
        artisanId: json?['artisanId'] as int?,
        role: json?['role'] as String?,
        nomComplet: (json?['nomComplet'] as String?)?.trim().isNotEmpty == true
            ? json!['nomComplet'] as String
            : 'Utilisateur Maboko',
        avatarUrl: json?['avatarUrl'] as String?,
        metier: json?['metier'] as String?,
        matricule: json?['matricule'] as String?,
      );
}

/// Publication du fil d'actualité (§5.1.4).
class Publication {
  Publication({
    required this.id,
    required this.auteur,
    required this.medias,
    required this.description,
    this.typesMedias = const [],
    this.likesCount = 0,
    this.commentsCount = 0,
    this.isLiked = false,
    this.isSaved = false,
    this.auteurEnConfiance = false,
    this.publieLe,
  });

  final int id;
  final AuteurPublication auteur;
  final List<String> medias;
  final String description;

  /// Même ordre que [medias] : `image` ou `video`.
  final List<String> typesMedias;

  bool estVideo(int rang) => rang < typesMedias.length && typesMedias[rang] == 'video';
  bool get aUneVideo => typesMedias.contains('video');

  // Mutables : le like, le commentaire et l'enregistrement se répercutent
  // immédiatement à l'écran, sans recharger tout le fil.
  int likesCount;
  int commentsCount;
  bool isLiked;
  bool isSaved;

  /// L'auteur est dans « Mes artisans de confiance » du lecteur.
  bool auteurEnConfiance;

  final DateTime? publieLe;

  String? get premierMedia => medias.isEmpty ? null : medias.first;

  factory Publication.depuisJson(Map<String, dynamic> json) => Publication(
        id: json['id'] as int,
        auteur: AuteurPublication.depuisJson(json['auteur'] as Map<String, dynamic>?),
        medias: ((json['medias'] as List?) ?? [])
            .map((m) => m.toString())
            .where((m) => m.isNotEmpty)
            .toList(),
        description: json['description'] as String? ?? '',
        typesMedias: ((json['typesMedias'] as List?) ?? []).map((t) => t.toString()).toList(),
        likesCount: json['likesCount'] as int? ?? 0,
        commentsCount: json['commentsCount'] as int? ?? 0,
        isLiked: json['isLiked'] as bool? ?? false,
        isSaved: json['isSaved'] as bool? ?? false,
        auteurEnConfiance: json['auteurEnConfiance'] as bool? ?? false,
        publieLe: DateTime.tryParse(json['publieLe'] as String? ?? ''),
      );
}

/// Nature d'une story : photo, vidéo ou texte sur fond coloré.
enum TypeStory {
  image,
  video,
  texte;

  static TypeStory depuis(String? valeur) => switch (valeur) {
        'video' => TypeStory.video,
        'texte' => TypeStory.texte,
        _ => TypeStory.image,
      };
}

/// Story : mise en avant d'un travail récent, visible 24 heures.
class StoryItem {
  StoryItem({
    required this.id,
    required this.auteur,
    required this.mediaUrl,
    this.type = TypeStory.image,
    this.legende,
    this.couleurFond,
    this.dejaVue = false,
    this.vuesCount = 0,
    this.publieLe,
  });

  final int id;
  final AuteurPublication auteur;
  final String mediaUrl;
  final TypeStory type;
  final String? legende;

  /// Couleur de fond d'une story texte, au format `#RRGGBB`.
  final String? couleurFond;

  /// Mutable : passe à vrai dès que la story est regardée dans le lecteur,
  /// pour griser le cercle sans recharger le fil.
  bool dejaVue;

  final int vuesCount;
  final DateTime? publieLe;

  bool get estVideo => type == TypeStory.video;
  bool get estTexte => type == TypeStory.texte;

  factory StoryItem.depuisJson(Map<String, dynamic> json, {AuteurPublication? auteur}) => StoryItem(
        id: json['id'] as int,
        auteur: auteur ?? AuteurPublication.depuisJson(json['auteur'] as Map<String, dynamic>?),
        // « media_url » : ancienne forme renvoyée par /stories/me.
        mediaUrl: (json['mediaUrl'] ?? json['media_url']) as String? ?? '',
        type: TypeStory.depuis(json['type'] as String?),
        legende: json['legende'] as String?,
        couleurFond: json['couleurFond'] as String?,
        dejaVue: json['dejaVue'] as bool? ?? false,
        vuesCount: (json['vuesCount'] ?? json['vues_count']) as int? ?? 0,
        publieLe: DateTime.tryParse(json['publieLe'] as String? ?? ''),
      );
}

/// Les stories d'un même auteur, regroupées comme un cercle sur Instagram.
class GroupeStories {
  GroupeStories(this.auteur, this.stories);

  final AuteurPublication auteur;
  final List<StoryItem> stories;

  /// Toutes vues : le cercle passe au gris.
  bool get toutesVues => stories.every((s) => s.dejaVue);

  /// Regroupe par auteur en gardant l'ordre d'arrivée des auteurs, et met
  /// chaque groupe dans l'ordre chronologique (la plus ancienne d'abord).
  static List<GroupeStories> regrouper(List<StoryItem> stories) {
    final parAuteur = <int, GroupeStories>{};
    for (final story in stories) {
      parAuteur.putIfAbsent(story.auteur.id, () => GroupeStories(story.auteur, [])).stories.add(story);
    }
    for (final groupe in parAuteur.values) {
      groupe.stories.sort((a, b) =>
          (a.publieLe ?? DateTime(0)).compareTo(b.publieLe ?? DateTime(0)));
    }
    final groupes = parAuteur.values.toList();
    // Les cercles pas encore vus passent devant, comme sur Instagram.
    groupes.sort((a, b) => (a.toutesVues ? 1 : 0).compareTo(b.toutesVues ? 1 : 0));
    return groupes;
  }
}

/// Profil public d'un membre, façon Instagram : aucune information
/// personnelle (ni téléphone, ni email, ni adresse).
class ProfilPublic {
  ProfilPublic({
    required this.id,
    required this.nomComplet,
    this.artisanId,
    this.role,
    this.matricule,
    this.avatarUrl,
    this.metier,
    this.bio,
    this.publications = 0,
    this.videos = 0,
    this.abonnes = 0,
    this.abonnements = 0,
    this.estAbonne = false,
    this.estMoi = false,
    this.storyEnLigne = false,
    this.peutEtreSuivi = true,
    this.boutique,
  });

  final int id;
  final int? artisanId;
  final String? role;
  final String nomComplet;
  final String? matricule;
  final String? avatarUrl;
  final String? metier;
  final String? bio;
  final int publications;
  final int videos;

  // Mutables : le bouton Suivre met à jour l'écran sans recharger.
  int abonnes;
  int abonnements;
  bool estAbonne;

  final bool estMoi;
  final bool storyEnLigne;

  /// Seuls les artisans et les boutiques validées peuvent être suivis.
  final bool peutEtreSuivi;

  /// Fiche pratique (horaires, adresse, contact) quand le profil est une boutique.
  final Boutique? boutique;

  AuteurPublication get commeAuteur => AuteurPublication(
        id: id,
        artisanId: artisanId,
        role: role,
        nomComplet: nomComplet,
        avatarUrl: avatarUrl,
        metier: metier,
        matricule: matricule,
      );

  factory ProfilPublic.depuisJson(Map<String, dynamic> json) => ProfilPublic(
        id: json['id'] as int,
        artisanId: json['artisanId'] as int?,
        role: json['role'] as String?,
        nomComplet: json['nomComplet'] as String? ?? 'Membre Maboko',
        matricule: json['matricule'] as String?,
        avatarUrl: json['avatarUrl'] as String?,
        metier: json['metier'] as String?,
        bio: json['bio'] as String?,
        publications: json['publications'] as int? ?? 0,
        videos: json['videos'] as int? ?? 0,
        abonnes: json['abonnes'] as int? ?? 0,
        abonnements: json['abonnements'] as int? ?? 0,
        estAbonne: json['estAbonne'] as bool? ?? false,
        estMoi: json['estMoi'] as bool? ?? false,
        storyEnLigne: json['storyEnLigne'] as bool? ?? false,
        peutEtreSuivi: json['peutEtreSuivi'] as bool? ?? true,
        boutique: json['boutique'] is Map<String, dynamic>
            ? Boutique.depuisJson(json['boutique'] as Map<String, dynamic>)
            : null,
      );
}

/// Une ligne des listes « abonnés » et « abonnements » d'un profil.
class MembreSuivi {
  MembreSuivi({
    required this.id,
    required this.nomComplet,
    this.role,
    this.avatarUrl,
    this.metier,
    this.estAbonne = false,
    this.peutEtreSuivi = false,
    this.estMoi = false,
  });

  final int id;
  final String nomComplet;
  final String? role;
  final String? avatarUrl;
  final String? metier;

  /// Mutable : le bouton Suivre de la ligne se met à jour sans recharger.
  bool estAbonne;
  final bool peutEtreSuivi;
  final bool estMoi;

  AuteurPublication get commeAuteur => AuteurPublication(
        id: id,
        role: role,
        nomComplet: nomComplet,
        avatarUrl: avatarUrl,
        metier: metier,
      );

  factory MembreSuivi.depuisJson(Map<String, dynamic> json) => MembreSuivi(
        id: json['id'] as int,
        nomComplet: json['nomComplet'] as String? ?? 'Membre Maboko',
        role: json['role'] as String?,
        avatarUrl: json['avatarUrl'] as String?,
        metier: json['metier'] as String?,
        estAbonne: json['estAbonne'] as bool? ?? false,
        peutEtreSuivi: json['peutEtreSuivi'] as bool? ?? false,
        estMoi: json['estMoi'] as bool? ?? false,
      );
}

/// Une page des listes d'abonnés ou d'abonnements.
typedef PageMembres = ({List<MembreSuivi> membres, bool derniere, int total});

/// Une page du fil « Pour toi ».
typedef PageFil = ({List<Publication> publications, bool derniere});

/// Commentaire sur une publication.
class Commentaire {
  const Commentaire({
    required this.id,
    required this.contenu,
    required this.auteurNom,
    this.auteurAvatar,
    this.publieLe,
  });

  final int id;
  final String contenu;
  final String auteurNom;
  final String? auteurAvatar;
  final DateTime? publieLe;

  factory Commentaire.depuisJson(Map<String, dynamic> json) {
    final auteur = json['auteur'] as Map<String, dynamic>?;

    return Commentaire(
      id: json['id'] as int,
      contenu: json['contenu'] as String? ?? '',
      auteurNom: (auteur?['nomComplet'] as String?)?.trim().isNotEmpty == true
          ? auteur!['nomComplet'] as String
          : 'Utilisateur Maboko',
      auteurAvatar: auteur?['avatarUrl'] as String?,
      publieLe: DateTime.tryParse(json['publieLe'] as String? ?? ''),
    );
  }
}