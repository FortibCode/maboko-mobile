/// Point d'un trajet.
class PointTrajet {
  const PointTrajet({required this.adresse, required this.latitude, required this.longitude});

  final String adresse;
  final double latitude;
  final double longitude;

  factory PointTrajet.depuisJson(Map<String, dynamic>? json) => PointTrajet(
        adresse: json?['adresse'] as String? ?? '',
        latitude: (json?['latitude'] as num?)?.toDouble() ?? 0,
        longitude: (json?['longitude'] as num?)?.toDouble() ?? 0,
      );
}

/// Chauffeur attribué à une course, vu par le client.
class ChauffeurCourse {
  const ChauffeurCourse({
    required this.id,
    required this.nomComplet,
    this.vehicule,
    this.plaque,
    this.telephone,
    this.noteMoyenne = 0,
    this.latitude,
    this.longitude,
  });

  final int id;
  final String nomComplet;
  final String? vehicule;
  final String? plaque;
  final String? telephone;
  final double noteMoyenne;
  final double? latitude;
  final double? longitude;

  bool get aUnePosition => latitude != null && longitude != null;

  factory ChauffeurCourse.depuisJson(Map<String, dynamic> json) {
    final position = json['position'] as Map<String, dynamic>?;

    return ChauffeurCourse(
      id: json['id'] as int? ?? 0,
      nomComplet: (json['nomComplet'] as String?)?.trim().isNotEmpty == true
          ? json['nomComplet'] as String
          : 'Chauffeur Maboko',
      vehicule: json['vehicule'] as String?,
      plaque: json['plaque'] as String?,
      telephone: json['telephone'] as String?,
      noteMoyenne: (json['noteMoyenne'] as num?)?.toDouble() ?? 0,
      latitude: (position?['latitude'] as num?)?.toDouble(),
      longitude: (position?['longitude'] as num?)?.toDouble(),
    );
  }
}

/// Course « Allô Chauffeur » (§5.1.8, §5.3).
class Course {
  const Course({
    required this.id,
    required this.statut,
    required this.typeVehicule,
    this.courseParentId,
    this.estSuiteDeCourse = false,
    this.heureSouhaitee,
    this.distancePriseEnChargeKm,
    required this.depart,
    required this.arrivee,
    this.distanceKm = 0,
    this.dureeEstimeeMin = 0,
    this.tarifEstime = 0,
    this.tarifFinal,
    this.prixClient,
    this.prixChauffeur,
    this.chauffeur,
    this.clientNom,
    this.annuleePar,
    this.termineeLe,
    this.creeeLe,
    this.codeConfirmation,
  });

  final int id;
  final int? courseParentId;
  final bool estSuiteDeCourse;
  final DateTime? heureSouhaitee;
  final String statut;
  final String typeVehicule;

  /// Distance qui sépare le chauffeur du point de prise en charge (§5.3.1).
  /// Renseignée uniquement sur les courses qui lui sont proposées.
  final double? distancePriseEnChargeKm;
  final PointTrajet depart;
  final PointTrajet arrivee;
  final double distanceKm;
  final int dureeEstimeeMin;
  final double tarifEstime;
  final double? tarifFinal;
  final ChauffeurCourse? chauffeur;
  final String? clientNom;
  final String? annuleePar;

  /// Prix proposé par le client lors d'une négociation (§5.1.9).
  final double? prixClient;

  /// Prix proposé par le chauffeur lors d'une négociation (§5.1.9).
  final double? prixChauffeur;

  /// Code à 4 chiffres fourni par le serveur quand il l'expose.
  ///
  /// En simulation, il est dérivé de l'identifiant de course via
  /// [codeConfirmation] : les deux téléphones voient le même code sans
  /// backend. Quand l'API sera prête, ce champ viendra de la réponse JSON.
  final String? codeConfirmation;

  /// Horodatages exposés par l'API, utiles à l'historique du chauffeur.
  final DateTime? termineeLe;
  final DateTime? creeeLe;

  bool get chercheChauffeur => statut == 'recherche';

  /// Un chauffeur a proposé un autre prix, en attente de la réponse du client.
  bool get enNegociation => statut == 'negociation';

  bool get estActive =>
      const ['acceptee', 'en_route', 'prise_en_charge'].contains(statut);

  bool get estCloturee => const ['terminee', 'annulee'].contains(statut);

  bool get clientABord => statut == 'prise_en_charge';

  double get prixAffiche => prixChauffeur ?? prixClient ?? tarifFinal ?? tarifEstime;

  String? get heureFormatee {
    final h = heureSouhaitee?.toLocal();
    if (h == null) return null;
    final maintenant = DateTime.now();
    final hh = h.hour.toString().padLeft(2, '0');
    final mm = h.minute.toString().padLeft(2, '0');
    if (h.year == maintenant.year && h.month == maintenant.month && h.day == maintenant.day) {
      return 'Aujourd’hui à $hh:$mm';
    }
    final demain = maintenant.add(const Duration(days: 1));
    if (h.year == demain.year && h.month == demain.month && h.day == demain.day) {
      return 'Demain à $hh:$mm';
    }
    final dd = h.day.toString().padLeft(2, '0');
    final mo = h.month.toString().padLeft(2, '0');
    return '$dd/$mo à $hh:$mm';
  }

  /// Code à 4 chiffres que le client communique au chauffeur en fin de course.
  ///
  /// Simulation : dérivé de façon déterministe de l'identifiant de course,
  /// donc identique sur le téléphone du client et celui du chauffeur. Quand
  /// le serveur produira le code, le champ [codeConfirmation] prendra le
  /// relais automatiquement.
  String get codePin =>
      codeConfirmation ?? ((id * 7919) % 10000).toString().padLeft(4, '0');

  factory Course.depuisJson(Map<String, dynamic> json) {
    final chauffeur = json['chauffeur'] as Map<String, dynamic>?;
    final client = json['client'] as Map<String, dynamic>?;

    return Course(
      id: json['id'] as int,
      courseParentId: json['courseParentId'] as int?,
      estSuiteDeCourse: json['estSuiteDeCourse'] as bool? ?? (json['courseParentId'] != null),
      heureSouhaitee: DateTime.tryParse(json['heureSouhaitee'] as String? ?? ''),
      statut: json['statut'] as String,
      typeVehicule: json['typeVehicule'] as String? ?? 'moto',
      distancePriseEnChargeKm: (json['distancePriseEnChargeKm'] as num?)?.toDouble(),
      depart: PointTrajet.depuisJson(json['depart'] as Map<String, dynamic>?),
      arrivee: PointTrajet.depuisJson(json['arrivee'] as Map<String, dynamic>?),
      distanceKm: (json['distanceKm'] as num?)?.toDouble() ?? 0,
      dureeEstimeeMin: json['dureeEstimeeMin'] as int? ?? 0,
      tarifEstime: (json['tarifEstime'] as num?)?.toDouble() ?? 0,
      tarifFinal: (json['tarifFinal'] as num?)?.toDouble(),
      prixClient: (json['prixClient'] as num?)?.toDouble(),
      prixChauffeur: (json['prixChauffeur'] as num?)?.toDouble(),
      chauffeur: chauffeur == null ? null : ChauffeurCourse.depuisJson(chauffeur),
      clientNom: (client?['nomComplet'] as String?)?.trim(),
      annuleePar: json['annuleePar'] as String?,
      termineeLe: DateTime.tryParse(json['termineeLe'] as String? ?? ''),
      creeeLe: DateTime.tryParse(json['creeeLe'] as String? ?? ''),
      codeConfirmation: json['codeConfirmation'] as String?,
    );
  }

  /// Alias de [depuisJson] pour compatibilité avec les nouveaux écrans.
  factory Course.fromJson(Map<String, dynamic> json) => Course.depuisJson(json);
}


/// Estimation affichée avant la réservation.
class EstimationCourse {
  const EstimationCourse({
    required this.distanceKm,
    required this.dureeMin,
    required this.tarif,
  });

  final double distanceKm;
  final int dureeMin;
  final double tarif;

  factory EstimationCourse.depuisJson(Map<String, dynamic> json) => EstimationCourse(
        distanceKm: (json['distanceKm'] as num?)?.toDouble() ?? 0,
        dureeMin: json['dureeMin'] as int? ?? 0,
        tarif: (json['tarif'] as num?)?.toDouble() ?? 0,
      );
}

/// Revenus du chauffeur (§5.3.4).
class RevenusChauffeur {
  const RevenusChauffeur({
    required this.aujourdhui,
    required this.coursesAujourdhui,
    required this.totalSemaine,
    required this.total,
    required this.semaine,
    required this.nbCoursesTerminees,
    this.detail = const DetailActiviteChauffeur(),
  });

  final double aujourdhui;
  final int coursesAujourdhui;
  final double totalSemaine;
  final double total;
  final List<({String jour, double total, int courses})> semaine;
  final int nbCoursesTerminees;

  /// Indicateurs du tableau de bord (mois, acceptation, distance...).
  final DetailActiviteChauffeur detail;

  factory RevenusChauffeur.depuisJson(Map<String, dynamic> json) => RevenusChauffeur(
        aujourdhui: (json['aujourdhui'] as num?)?.toDouble() ?? 0,
        coursesAujourdhui: json['coursesAujourdhui'] as int? ?? 0,
        totalSemaine: (json['totalSemaine'] as num?)?.toDouble() ?? 0,
        total: (json['total'] as num?)?.toDouble() ?? 0,
        nbCoursesTerminees: json['nbCoursesTerminees'] as int? ?? 0,
        semaine: ((json['semaine'] as List?) ?? []).map((j) {
          final entree = j as Map<String, dynamic>;

          return (
            jour: entree['jour'] as String? ?? '',
            total: (entree['total'] as num?)?.toDouble() ?? 0,
            courses: entree['courses'] as int? ?? 0,
          );
        }).toList(),
        detail: DetailActiviteChauffeur.depuisJson(json['detail'] as Map<String, dynamic>?),
      );
}

/// Course terminée, résumée pour le tableau de bord.
class CourseResumee {
  const CourseResumee({
    required this.id,
    required this.depart,
    required this.arrivee,
    required this.prix,
    this.distanceKm,
    this.termineeLe,
  });

  final int id;
  final String depart;
  final String arrivee;
  final double prix;
  final double? distanceKm;
  final DateTime? termineeLe;

  factory CourseResumee.depuisJson(Map<String, dynamic> json) => CourseResumee(
        id: json['id'] as int,
        depart: json['depart'] as String? ?? '',
        arrivee: json['arrivee'] as String? ?? '',
        prix: (json['prix'] as num?)?.toDouble() ?? 0,
        distanceKm: (json['distanceKm'] as num?)?.toDouble(),
        termineeLe: DateTime.tryParse(json['termineeLe'] as String? ?? ''),
      );
}

/// Activité détaillée du chauffeur : mois en cours comparé au précédent,
/// acceptation, distance, annulations, dernières courses.
class DetailActiviteChauffeur {
  const DetailActiviteChauffeur({
    this.revenusMois = 0,
    this.revenusMoisPrecedent = 0,
    this.coursesMois = 0,
    this.coursesMoisPrecedent = 0,
    this.coursesSemaine = 0,
    this.prixMoyen = 0,
    this.distanceMoisKm = 0,
    this.distanceTotaleKm = 0,
    this.tauxAcceptation,
    this.refusees = 0,
    this.annuleesParMoi = 0,
    this.annuleesParClient = 0,
    this.noteMoyenne = 0,
    this.dernieresCourses = const [],
  });

  final double revenusMois;
  final double revenusMoisPrecedent;
  final int coursesMois;
  final int coursesMoisPrecedent;
  final int coursesSemaine;
  final double prixMoyen;
  final double distanceMoisKm;
  final double distanceTotaleKm;

  /// En pourcentage ; null tant qu'il n'a ni pris ni refusé de course.
  final int? tauxAcceptation;
  final int refusees;
  final int annuleesParMoi;
  final int annuleesParClient;
  final double noteMoyenne;
  final List<CourseResumee> dernieresCourses;

  factory DetailActiviteChauffeur.depuisJson(Map<String, dynamic>? json) => DetailActiviteChauffeur(
        revenusMois: (json?['revenusMois'] as num?)?.toDouble() ?? 0,
        revenusMoisPrecedent: (json?['revenusMoisPrecedent'] as num?)?.toDouble() ?? 0,
        coursesMois: json?['coursesMois'] as int? ?? 0,
        coursesMoisPrecedent: json?['coursesMoisPrecedent'] as int? ?? 0,
        coursesSemaine: json?['coursesSemaine'] as int? ?? 0,
        prixMoyen: (json?['prixMoyen'] as num?)?.toDouble() ?? 0,
        distanceMoisKm: (json?['distanceMoisKm'] as num?)?.toDouble() ?? 0,
        distanceTotaleKm: (json?['distanceTotaleKm'] as num?)?.toDouble() ?? 0,
        tauxAcceptation: json?['tauxAcceptation'] as int?,
        refusees: json?['refusees'] as int? ?? 0,
        annuleesParMoi: json?['annuleesParMoi'] as int? ?? 0,
        annuleesParClient: json?['annuleesParClient'] as int? ?? 0,
        noteMoyenne: (json?['noteMoyenne'] as num?)?.toDouble() ?? 0,
        dernieresCourses: ((json?['dernieresCourses'] as List?) ?? [])
            .map((c) => CourseResumee.depuisJson(c as Map<String, dynamic>))
            .toList(),
      );
}

/// État de la fiche chauffeur.
class EtatChauffeur {
  const EtatChauffeur({
    required this.ficheManquante,
    this.id,
    this.typeVehicule,
    this.vehicule,
    this.plaque,
    this.enLigne = false,
    this.disponible = false,
    this.noteMoyenne = 0,
    this.nbCoursesTerminees = 0,
    this.statutValidation,
    this.motifRefus,
    this.permisConduire,
    this.permisCategories,
    this.estClimatise = false,
    this.justificationAttendue,
  });

  final bool ficheManquante;
  final int? id;
  final String? typeVehicule;
  final String? vehicule;
  final String? plaque;
  final bool enLigne;
  final bool disponible;
  final double noteMoyenne;
  final int nbCoursesTerminees;

  /// Validation de la fiche par l'administrateur, et motif s'il l'a refusée.
  final String? statutValidation;
  final String? motifRefus;

  final String? permisConduire;
  final String? permisCategories;
  final bool estClimatise;

  /// Modification de profil que l'équipe Maboko demande de justifier.
  final JustificationAttendue? justificationAttendue;

  bool get estRefuse => statutValidation == 'rejete';
  bool get enAttenteValidation => statutValidation == 'en_attente';

  factory EtatChauffeur.depuisJson(Map<String, dynamic> json) => EtatChauffeur(
        ficheManquante: json['ficheManquante'] as bool? ?? false,
        id: json['id'] as int?,
        typeVehicule: json['typeVehicule'] as String?,
        vehicule: json['vehicule'] as String?,
        plaque: json['plaque'] as String?,
        enLigne: json['enLigne'] as bool? ?? false,
        disponible: json['disponible'] as bool? ?? false,
        noteMoyenne: (json['noteMoyenne'] as num?)?.toDouble() ?? 0,
        nbCoursesTerminees: json['nbCoursesTerminees'] as int? ?? 0,
        statutValidation: json['statutValidation'] as String?,
        motifRefus: json['motifRefus'] as String?,
        permisConduire: json['permisConduire'] as String?,
        permisCategories: json['permisCategories'] as String?,
        estClimatise: json['estClimatise'] as bool? ?? false,
        justificationAttendue: json['justificationAttendue'] is Map<String, dynamic>
            ? JustificationAttendue.depuisJson(json['justificationAttendue'] as Map<String, dynamic>)
            : null,
      );
}

/// Demande de justification après une modification de profil : rappelée
/// en tête de l'accueil jusqu'à ce que le chauffeur réponde dans Messages.
class JustificationAttendue {
  const JustificationAttendue({required this.id, required this.champs, this.conversationId});

  final int id;
  final List<String> champs;
  final int? conversationId;

  factory JustificationAttendue.depuisJson(Map<String, dynamic> json) => JustificationAttendue(
        id: json['id'] as int,
        champs: ((json['champs'] as List?) ?? []).map((c) => c.toString()).toList(),
        conversationId: json['conversationId'] as int?,
      );
}

/// Résumé du chauffeur exposé dans les réponses de négociation (§5.1.9).
///
/// Utilisé par les nouveaux écrans de négociation de prix ; plus léger que
/// [ChauffeurCourse] qui sert, lui, au suivi de course.
class ChauffeurResume {
  const ChauffeurResume({
    required this.id,
    required this.nomComplet,
    required this.telephone,
    this.avatarUrl,
    this.vehiculeModele,
    this.plaque,
  });

  final int id;
  final String nomComplet;
  final String telephone;
  final String? avatarUrl;
  final String? vehiculeModele;
  final String? plaque;

  factory ChauffeurResume.fromJson(Map<String, dynamic> json) => ChauffeurResume(
        id: json['id'] as int? ?? 0,
        nomComplet: json['nom_complet'] as String? ?? 'Chauffeur',
        telephone: json['telephone'] as String? ?? '',
        avatarUrl: json['avatar_url'] as String?,
        vehiculeModele: json['vehicule_modele'] as String?,
        plaque: json['plaque_immatriculation'] as String?,
      );
}