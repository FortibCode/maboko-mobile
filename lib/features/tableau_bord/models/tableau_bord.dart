import '../../artisans/models/artisan.dart';
import '../../demandes/models/demande.dart';

/// Compteurs d'un parcours : demandes côté client, missions côté artisan.
class Compteurs {
  const Compteurs({
    this.total = 0,
    this.enAttente = 0,
    this.enCours = 0,
    this.terminees = 0,
  });

  final int total;
  final int enAttente;
  final int enCours;
  final int terminees;

  factory Compteurs.depuisJson(Map<String, dynamic>? json) => Compteurs(
        total: json?['total'] as int? ?? 0,
        enAttente: json?['enAttente'] as int? ?? 0,
        enCours: json?['enCours'] as int? ?? 0,
        terminees: json?['terminees'] as int? ?? 0,
      );
}

/// Indicateurs d'activité détaillés de l'artisan.
class PerformanceArtisan {
  const PerformanceArtisan({
    this.tauxAcceptation,
    this.refusees = 0,
    this.annulees = 0,
    this.termineesMois = 0,
    this.termineesMoisPrecedent = 0,
    this.revenusMoisPrecedent = 0,
    this.panierMoyen = 0,
  });

  /// En pourcentage ; null tant qu'aucune demande n'a été acceptée ni refusée.
  final int? tauxAcceptation;
  final int refusees;
  final int annulees;
  final int termineesMois;
  final int termineesMoisPrecedent;
  final double revenusMoisPrecedent;
  final double panierMoyen;

  factory PerformanceArtisan.depuisJson(Map<String, dynamic>? json) => PerformanceArtisan(
        tauxAcceptation: json?['tauxAcceptation'] as int?,
        refusees: json?['refusees'] as int? ?? 0,
        annulees: json?['annulees'] as int? ?? 0,
        termineesMois: json?['termineesMois'] as int? ?? 0,
        termineesMoisPrecedent: json?['termineesMoisPrecedent'] as int? ?? 0,
        revenusMoisPrecedent: (json?['revenusMoisPrecedent'] as num?)?.toDouble() ?? 0,
        panierMoyen: (json?['panierMoyen'] as num?)?.toDouble() ?? 0,
      );
}

/// Audience de l'artisan sur le fil d'actualité.
class VisibiliteArtisan {
  const VisibiliteArtisan({
    this.abonnes = 0,
    this.publications = 0,
    this.likesRecus = 0,
    this.commentairesRecus = 0,
    this.storiesActives = 0,
    this.vuesStories = 0,
  });

  final int abonnes;
  final int publications;
  final int likesRecus;
  final int commentairesRecus;
  final int storiesActives;
  final int vuesStories;

  factory VisibiliteArtisan.depuisJson(Map<String, dynamic>? json) => VisibiliteArtisan(
        abonnes: json?['abonnes'] as int? ?? 0,
        publications: json?['publications'] as int? ?? 0,
        likesRecus: json?['likesRecus'] as int? ?? 0,
        commentairesRecus: json?['commentairesRecus'] as int? ?? 0,
        storiesActives: json?['storiesActives'] as int? ?? 0,
        vuesStories: json?['vuesStories'] as int? ?? 0,
      );
}

/// Tableau de bord du compte connecté (§5.1.10 et §5.2.1).
class TableauBord {
  const TableauBord({
    required this.role,
    required this.compteurs,
    this.ficheManquante = false,
    this.favoris = 0,
    this.avisDeposes = 0,
    this.montantEngage = 0,
    this.revenusTotal = 0,
    this.revenusMois = 0,
    this.revenusParMois = const [],
    this.noteMoyenne = 0,
    this.nbAvis = 0,
    this.badges = const [],
    this.plan,
    this.planFinLe,
    this.dernieresDemandes = const [],
    this.performance = const PerformanceArtisan(),
    this.visibilite = const VisibiliteArtisan(),
    this.repartitionNotes = const {},
    this.derniersAvis = const [],
    this.statutValidation,
    this.motifRefus,
  });

  final String role;
  final Compteurs compteurs;
  final bool ficheManquante;

  // Client
  final int favoris;
  final int avisDeposes;
  final double montantEngage;

  // Artisan
  final double revenusTotal;
  final double revenusMois;
  final List<({String mois, double total})> revenusParMois;
  final double noteMoyenne;
  final int nbAvis;
  final List<BadgeConfiance> badges;
  final String? plan;
  final String? planFinLe;

  final List<Demande> dernieresDemandes;

  // Artisan — détail
  final PerformanceArtisan performance;
  final VisibiliteArtisan visibilite;

  /// Nombre d'avis par note, de 5 à 1 étoile.
  final Map<int, int> repartitionNotes;
  final List<Avis> derniersAvis;

  /// Validation de la fiche par l'administrateur, et motif s'il l'a refusée.
  final String? statutValidation;
  final String? motifRefus;

  bool get estRefuse => statutValidation == 'rejete';

  bool get estArtisan => role == 'artisan';

  factory TableauBord.depuisJson(Map<String, dynamic> json) {
    final revenus = json['revenus'] as Map<String, dynamic>?;
    final abonnement = json['abonnement'] as Map<String, dynamic>?;
    final reputation = json['reputation'] as Map<String, dynamic>?;
    final validation = json['validation'] as Map<String, dynamic>?;
    final repartition = reputation?['repartition'] as Map<String, dynamic>?;

    return TableauBord(
      role: json['role'] as String? ?? 'client',
      ficheManquante: json['ficheManquante'] as bool? ?? false,
      compteurs: Compteurs.depuisJson(
        (json['missions'] ?? json['demandes']) as Map<String, dynamic>?,
      ),
      favoris: json['favoris'] as int? ?? 0,
      avisDeposes: json['avisDeposes'] as int? ?? 0,
      montantEngage: (json['montantEngage'] as num?)?.toDouble() ?? 0,
      revenusTotal: (revenus?['total'] as num?)?.toDouble() ?? 0,
      revenusParMois: ((revenus?['parMois'] as List?) ?? []).map((m) {
        final entree = m as Map<String, dynamic>;
        return (
          mois: entree['mois'] as String? ?? '',
          total: (entree['total'] as num?)?.toDouble() ?? 0,
        );
      }).toList(),
      revenusMois: (revenus?['moisCourant'] as num?)?.toDouble() ?? 0,
      noteMoyenne: (json['noteMoyenne'] as num?)?.toDouble() ?? 0,
      nbAvis: json['nbAvis'] as int? ?? 0,
      badges: ((json['badges'] as List?) ?? [])
          .map((b) => BadgeConfiance.depuisJson(b as Map<String, dynamic>))
          .toList(),
      plan: abonnement?['plan'] as String?,
      planFinLe: abonnement?['finLe'] as String?,
      dernieresDemandes: ((json['dernieresDemandes'] as List?) ?? [])
          .map((d) => Demande.depuisJson(d as Map<String, dynamic>))
          .toList(),
      performance: PerformanceArtisan.depuisJson(json['performance'] as Map<String, dynamic>?),
      visibilite: VisibiliteArtisan.depuisJson(json['visibilite'] as Map<String, dynamic>?),
      repartitionNotes: {
        for (var note = 5; note >= 1; note--) note: (repartition?['$note'] as num?)?.toInt() ?? 0,
      },
      statutValidation: validation?['statut'] as String?,
      motifRefus: validation?['motifRefus'] as String?,
      derniersAvis: ((reputation?['derniersAvis'] as List?) ?? [])
          .map((a) => Avis.depuisJson(a as Map<String, dynamic>))
          .toList(),
    );
  }
}