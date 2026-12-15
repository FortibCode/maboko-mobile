import '../../../core/network/api.dart';
import '../../compte/data/comptes_repository.dart';
import '../models/boutique.dart';

/// Champs d'une fiche boutique, communs à la création et à la modification.
class FicheBoutique {
  const FicheBoutique({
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
  });

  final String nom;
  final String? categorie;
  final String? description;
  final String? ville;
  final String? quartier;
  final String? adresse;
  final String? telephone;
  final String? whatsapp;
  final Map<String, Plage> horaires;
  final bool livraison;

  Map<String, dynamic> versJson() {
    String? texte(String? valeur) => valeur == null || valeur.trim().isEmpty ? null : valeur.trim();

    return {
      'nom': nom.trim(),
      'categorie': categorie,
      'description': texte(description),
      'ville': texte(ville),
      'quartier': texte(quartier),
      'adresse': texte(adresse),
      'telephone': texte(telephone),
      'whatsapp': texte(whatsapp),
      'livraison': livraison,
      'horaires': {
        for (final jour in joursSemaine) jour: horaires[jour]?.versJson(),
      },
    };
  }
}

class BoutiqueRepository {
  const BoutiqueRepository();

  /// Crée la boutique de l'artisan connecté ; l'API ouvre aussitôt sa session.
  Future<SessionCompte> creer(FicheBoutique fiche, {String? logo}) async {
    final reponse = await api.post('/comptes/boutique', corps: {
      ...fiche.versJson(),
      if (logo != null) 'logo': logo,
    });

    return SessionCompte.depuisJson(reponse as Map<String, dynamic>);
  }

  /// Fiche de la boutique connectée (compte Boutique ouvert).
  Future<Boutique> maBoutique() async {
    final reponse = await api.get('/boutique') as Map<String, dynamic>;
    return Boutique.depuisJson(reponse['data'] as Map<String, dynamic>);
  }

  Future<Boutique> modifier(FicheBoutique fiche) async {
    final reponse = await api.patch('/boutique', corps: fiche.versJson()) as Map<String, dynamic>;
    return Boutique.depuisJson(reponse['data'] as Map<String, dynamic>);
  }

  /// Annuaire des boutiques validées, visible de tous.
  Future<PageBoutiques> annuaire({String recherche = '', String? categorie, int page = 1}) async {
    final reponse = await api.get('/boutiques', parametres: {
      'page': '$page',
      if (recherche.trim().isNotEmpty) 'q': recherche.trim(),
      if (categorie != null) 'categorie': categorie,
    }) as Map<String, dynamic>;
    final meta = reponse['meta'] as Map<String, dynamic>? ?? const {};

    return (
      boutiques: ((reponse['data'] as List?) ?? [])
          .map((b) => Boutique.depuisJson(b as Map<String, dynamic>))
          .toList(),
      derniere: (meta['page'] as int? ?? 1) >= (meta['derniere'] as int? ?? 1),
    );
  }
}
