/// Jours de la semaine, dans l'ordre attendu par l'API pour les horaires.
const joursSemaine = ['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'];

/// Catégories acceptées par l'API (Boutique::CATEGORIES).
const categoriesBoutique = [
  'Quincaillerie',
  'Bois & menuiserie',
  'Peinture',
  'Plomberie',
  'Électricité',
  'Maçonnerie',
  'Toiture',
  'Autre',
];

/// Plage d'ouverture d'un jour, au format « HH:mm ».
class Plage {
  const Plage(this.ouverture, this.fermeture);

  final String ouverture;
  final String fermeture;

  Map<String, String> versJson() => {'ouverture': ouverture, 'fermeture': fermeture};

  static Plage? depuisJson(Object? json) {
    if (json is! Map) return null;
    final ouverture = json['ouverture'] as String?;
    final fermeture = json['fermeture'] as String?;
    if (ouverture == null || fermeture == null) return null;
    return Plage(ouverture, fermeture);
  }
}

/// Fiche d'une boutique, telle que l'API la renvoie (BoutiqueResource).
class Boutique {
  const Boutique({
    required this.id,
    required this.utilisateurId,
    required this.nom,
    this.categorie,
    this.description,
    this.ville,
    this.quartier,
    this.adresse,
    this.telephone,
    this.whatsapp,
    this.horaires = const {},
    this.livraison = false,
    this.ouverteMaintenant = false,
    this.statutValidation = 'en_attente',
    this.motifRefus,
    this.logoUrl,
    this.abonnes = 0,
  });

  final int id;

  /// Compte (utilisateur) de la boutique : celui qu'on suit et dont on ouvre le profil.
  final int utilisateurId;
  final String nom;
  final String? categorie;
  final String? description;
  final String? ville;
  final String? quartier;
  final String? adresse;
  final String? telephone;
  final String? whatsapp;

  /// Clé : jour (`lundi`…). Absent ou null : fermé ce jour-là.
  final Map<String, Plage> horaires;
  final bool livraison;
  final bool ouverteMaintenant;
  final String statutValidation;
  final String? motifRefus;
  final String? logoUrl;
  final int abonnes;

  bool get estValidee => statutValidation == 'valide';
  bool get estRefusee => statutValidation == 'rejete';
  bool get estEnAttente => statutValidation == 'en_attente';

  String? get localisation {
    final morceaux = [quartier, ville].where((m) => m != null && m.trim().isNotEmpty);
    return morceaux.isEmpty ? null : morceaux.join(', ');
  }

  factory Boutique.depuisJson(Map<String, dynamic> json) {
    final brut = json['horaires'];
    final horaires = <String, Plage>{};
    if (brut is Map) {
      for (final jour in joursSemaine) {
        final plage = Plage.depuisJson(brut[jour]);
        if (plage != null) horaires[jour] = plage;
      }
    }

    return Boutique(
      id: json['id'] as int? ?? 0,
      utilisateurId: json['utilisateurId'] as int? ?? 0,
      nom: json['nom'] as String? ?? 'Boutique',
      categorie: json['categorie'] as String?,
      description: json['description'] as String?,
      ville: json['ville'] as String?,
      quartier: json['quartier'] as String?,
      adresse: json['adresse'] as String?,
      telephone: json['telephone'] as String?,
      whatsapp: json['whatsapp'] as String?,
      horaires: horaires,
      livraison: json['livraison'] as bool? ?? false,
      ouverteMaintenant: json['ouverteMaintenant'] as bool? ?? false,
      statutValidation: json['statutValidation'] as String? ?? 'en_attente',
      motifRefus: json['motifRefus'] as String?,
      logoUrl: json['logoUrl'] as String?,
      abonnes: json['abonnes'] as int? ?? 0,
    );
  }
}

/// Une page de l'annuaire des boutiques.
typedef PageBoutiques = ({List<Boutique> boutiques, bool derniere});
