import 'package:flutter_test/flutter_test.dart';
import 'package:maboko_mobile/core/session/role_utilisateur.dart';
import 'package:maboko_mobile/features/boutiques/data/boutique_repository.dart';
import 'package:maboko_mobile/features/boutiques/models/boutique.dart';
import 'package:maboko_mobile/features/fil/models/publication.dart';

void main() {
  test('le rôle boutique ouvre son propre espace, pas celui du client', () {
    final role = RoleMaboko.depuis('boutique');
    expect(role, RoleMaboko.boutique);
    expect(role.estBoutique, isTrue);
    expect(role.estClient, isFalse);
    expect(role.pourApi, 'boutique');
  });

  test('la fiche lit les horaires et ignore les jours fermés', () {
    final b = Boutique.depuisJson({
      'id': 3,
      'utilisateurId': 42,
      'nom': 'Quincaillerie du Plateau',
      'categorie': 'Quincaillerie',
      'quartier': 'Plateau',
      'ville': 'Brazzaville',
      'horaires': {
        'lundi': {'ouverture': '08:00', 'fermeture': '18:00'},
        'dimanche': null,
      },
      'statutValidation': 'valide',
      'ouverteMaintenant': true,
    });

    expect(b.utilisateurId, 42);
    expect(b.estValidee, isTrue);
    expect(b.horaires.keys, ['lundi']);
    expect(b.horaires['lundi']!.fermeture, '18:00');
    expect(b.localisation, 'Plateau, Brazzaville');
  });

  test('la fiche envoyée à l’API marque les jours fermés et vide les champs blancs', () {
    final json = const FicheBoutique(
      nom: '  Bois Mpila ',
      categorie: 'Bois & menuiserie',
      quartier: '   ',
      horaires: {'samedi': Plage('09:00', '13:00')},
      livraison: true,
    ).versJson();

    expect(json['nom'], 'Bois Mpila');
    expect(json['quartier'], isNull);
    expect(json['livraison'], isTrue);
    final horaires = json['horaires'] as Map;
    expect(horaires.length, 7);
    expect(horaires['samedi'], {'ouverture': '09:00', 'fermeture': '13:00'});
    expect(horaires['lundi'], isNull);
  });

  test('un profil de boutique porte sa fiche pratique', () {
    final profil = ProfilPublic.depuisJson({
      'id': 42,
      'role': 'boutique',
      'nomComplet': 'Quincaillerie du Plateau',
      'boutique': {'id': 3, 'utilisateurId': 42, 'nom': 'Quincaillerie du Plateau', 'telephone': '+242060000000'},
    });

    expect(profil.boutique?.telephone, '+242060000000');
    expect(profil.commeAuteur.estBoutique, isTrue);
  });
}
