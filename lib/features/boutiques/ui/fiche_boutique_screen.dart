import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/maboko_theme.dart';
import '../../../core/widgets/choix_photo.dart';
import '../../compte/ui/selecteur_comptes.dart';
import '../data/boutique_repository.dart';
import '../models/boutique.dart';

/// Création de la boutique d'un artisan, ou modification de sa fiche.
///
/// Sans [boutique] : création. Le logo, le nom et la catégorie suffisent, le
/// reste se complète plus tard. Le compte Boutique s'ouvre aussitôt, en
/// attente de validation par l'équipe Maboko.
///
/// Avec [boutique] : modification depuis le compte Boutique. Une boutique
/// refusée repart en attente de validation dès qu'elle est corrigée.
class FicheBoutiqueScreen extends StatefulWidget {
  const FicheBoutiqueScreen({super.key, this.boutique});

  final Boutique? boutique;

  @override
  State<FicheBoutiqueScreen> createState() => _FicheBoutiqueScreenState();
}

class _FicheBoutiqueScreenState extends State<FicheBoutiqueScreen> {
  static const _depot = BoutiqueRepository();

  final _cleFormulaire = GlobalKey<FormState>();
  late final _nom = TextEditingController(text: widget.boutique?.nom);
  late final _description = TextEditingController(text: widget.boutique?.description);
  late final _ville = TextEditingController(text: widget.boutique?.ville ?? 'Brazzaville');
  late final _quartier = TextEditingController(text: widget.boutique?.quartier);
  late final _adresse = TextEditingController(text: widget.boutique?.adresse);
  late final _telephone = TextEditingController(text: widget.boutique?.telephone);
  late final _whatsapp = TextEditingController(text: widget.boutique?.whatsapp);

  late String? _categorie = widget.boutique?.categorie;
  late bool _livraison = widget.boutique?.livraison ?? false;
  late final Map<String, Plage> _horaires = {...?widget.boutique?.horaires};
  String? _logo;

  bool _envoi = false;
  String? _erreur;

  bool get _creation => widget.boutique == null;

  @override
  void initState() {
    super.initState();
    // Horaires proposés par défaut à la création : du lundi au samedi, 8 h – 18 h.
    if (_creation) {
      for (final jour in joursSemaine.take(6)) {
        _horaires[jour] = const Plage('08:00', '18:00');
      }
    }
  }

  @override
  void dispose() {
    for (final c in [_nom, _description, _ville, _quartier, _adresse, _telephone, _whatsapp]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _choisirLogo() async {
    final photo = await choisirPhoto(context, largeurMax: 800);
    if (photo != null && mounted) setState(() => _logo = photo);
  }

  Future<void> _enregistrer() async {
    if (!_cleFormulaire.currentState!.validate()) return;

    setState(() {
      _envoi = true;
      _erreur = null;
    });

    final fiche = FicheBoutique(
      nom: _nom.text,
      categorie: _categorie,
      description: _description.text,
      ville: _ville.text,
      quartier: _quartier.text,
      adresse: _adresse.text,
      telephone: _telephone.text,
      whatsapp: _whatsapp.text,
      horaires: _horaires,
      livraison: _livraison,
    );

    try {
      if (_creation) {
        final session = await _depot.creer(fiche, logo: _logo);
        if (!mounted) return;
        // Comme un nouveau compte artisan : la boutique s'ouvre aussitôt.
        await ouvrirSessionCompte(context, session);
      } else {
        final modifiee = await _depot.modifier(fiche);
        if (!mounted) return;
        Navigator.pop(context, modifiee);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _envoi = false;
        _erreur = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_creation ? '' : 'Ma boutique'),
        leading: IconButton(
          icon: Icon(_creation ? Icons.close_rounded : Icons.arrow_back_rounded),
          tooltip: 'Annuler',
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _cleFormulaire,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            children: [
              if (_creation) ...[
                const Text('Créer ma boutique', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text(
                  'Vendez vos matériaux à tous les membres Maboko : clients, artisans et chauffeurs. '
                  'Votre boutique publie des photos et des vidéos comme un artisan. '
                  'Elle sera visible dès que l’équipe Maboko l’aura validée.',
                  style: TextStyle(color: context.texteSecondaireMaboko, height: 1.4),
                ),
                const SizedBox(height: 22),
                Center(child: _logoBoutique()),
                const SizedBox(height: 22),
              ] else if (widget.boutique!.estRefusee) ...[
                _bandeauRefus(widget.boutique!.motifRefus),
                const SizedBox(height: 18),
              ],
              _section('La boutique'),
              TextFormField(
                controller: _nom,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                maxLength: 120,
                decoration: _decoration('Nom de la boutique *', 'Ex. : Quincaillerie du Plateau'),
                validator: (v) => v == null || v.trim().isEmpty ? 'Donnez un nom à votre boutique.' : null,
              ),
              const SizedBox(height: 4),
              DropdownButtonFormField<String>(
                initialValue: _categorie,
                decoration: _decoration('Catégorie *', null),
                items: [
                  for (final c in categoriesBoutique) DropdownMenuItem(value: c, child: Text(c)),
                ],
                onChanged: _envoi ? null : (v) => setState(() => _categorie = v),
                validator: (v) => v == null ? 'Choisissez une catégorie.' : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _description,
                maxLines: 3,
                maxLength: 2000,
                textCapitalization: TextCapitalization.sentences,
                decoration: _decoration('Description', 'Ce que vous vendez, vos marques, vos prix…'),
              ),
              const SizedBox(height: 10),
              _section('Où vous trouver'),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _ville,
                      textCapitalization: TextCapitalization.words,
                      decoration: _decoration('Ville', null),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _quartier,
                      textCapitalization: TextCapitalization.words,
                      decoration: _decoration('Quartier', 'Ex. : Plateau'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _adresse,
                textCapitalization: TextCapitalization.sentences,
                maxLength: 255,
                decoration: _decoration('Adresse ou repère', 'Ex. : face au marché Total'),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _telephone,
                      keyboardType: TextInputType.phone,
                      decoration: _decoration('Téléphone', '+242 06…'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _whatsapp,
                      keyboardType: TextInputType.phone,
                      decoration: _decoration('WhatsApp', '+242 06…'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _livraison,
                activeThumbColor: MabokoCouleurs.secondaire,
                onChanged: _envoi ? null : (v) => setState(() => _livraison = v),
                title: const Text('Je livre mes clients'),
              ),
              const SizedBox(height: 6),
              _section('Horaires'),
              for (final jour in joursSemaine) _ligneHoraire(jour),
              if (_erreur != null) ...[
                const SizedBox(height: 12),
                Text(_erreur!, style: const TextStyle(color: MabokoCouleurs.danger)),
              ],
              const SizedBox(height: 20),
              SizedBox(
                height: 52,
                child: FilledButton(
                  onPressed: _envoi ? null : _enregistrer,
                  style: FilledButton.styleFrom(
                    backgroundColor: MabokoCouleurs.secondaire,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
                  ),
                  child: _envoi
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                        )
                      : Text(
                          _creation ? 'Créer ma boutique' : 'Enregistrer',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _section(String titre) => Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 10),
        child: Text(titre, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15.5)),
      );

  InputDecoration _decoration(String libelle, String? indice) => InputDecoration(
        labelText: libelle,
        hintText: indice,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      );

  Widget _bandeauRefus(String? motif) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: MabokoCouleurs.danger.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: MabokoCouleurs.danger.withValues(alpha: 0.4)),
        ),
        child: Text(
          'Votre boutique a été refusée${motif != null ? ' : $motif' : '.'}\n'
          'Corrigez la fiche puis enregistrez : elle repartira en validation.',
          style: const TextStyle(height: 1.4),
        ),
      );

  Widget _logoBoutique() {
    final octets = _logo == null ? null : base64Decode(_logo!.split(',').last);

    return GestureDetector(
      onTap: _envoi ? null : _choisirLogo,
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              CircleAvatar(
                radius: 46,
                backgroundColor: context.bordureMaboko,
                backgroundImage: octets == null ? null : MemoryImage(octets),
                child: octets == null
                    ? Icon(Icons.storefront_outlined, size: 36, color: context.texteSecondaireMaboko)
                    : null,
              ),
              const Positioned(
                right: -2,
                bottom: -2,
                child: CircleAvatar(
                  radius: 15,
                  backgroundColor: MabokoCouleurs.secondaire,
                  child: Icon(Icons.photo_camera_rounded, size: 16, color: Colors.white),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text('Logo de la boutique', style: TextStyle(fontSize: 12.5, color: context.texteSecondaireMaboko)),
        ],
      ),
    );
  }

  Widget _ligneHoraire(String jour) {
    final plage = _horaires[jour];
    final libelle = jour[0].toUpperCase() + jour.substring(1);

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          SizedBox(
            width: 92,
            child: Text(libelle, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          Switch(
            value: plage != null,
            activeThumbColor: MabokoCouleurs.secondaire,
            onChanged: _envoi
                ? null
                : (ouvert) => setState(() {
                      if (ouvert) {
                        _horaires[jour] = const Plage('08:00', '18:00');
                      } else {
                        _horaires.remove(jour);
                      }
                    }),
          ),
          const SizedBox(width: 6),
          if (plage == null)
            Text('Fermé', style: TextStyle(color: context.texteSecondaireMaboko))
          else ...[
            _heure(jour, plage.ouverture, ouverture: true),
            const Text(' – '),
            _heure(jour, plage.fermeture, ouverture: false),
          ],
        ],
      ),
    );
  }

  Widget _heure(String jour, String valeur, {required bool ouverture}) {
    return TextButton(
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: _envoi
          ? null
          : () async {
              final morceaux = valeur.split(':');
              final choisie = await showTimePicker(
                context: context,
                initialTime: TimeOfDay(hour: int.parse(morceaux[0]), minute: int.parse(morceaux[1])),
              );
              if (choisie == null || !mounted) return;
              final texte =
                  '${choisie.hour.toString().padLeft(2, '0')}:${choisie.minute.toString().padLeft(2, '0')}';
              final actuelle = _horaires[jour]!;
              final nouvelle = ouverture ? Plage(texte, actuelle.fermeture) : Plage(actuelle.ouverture, texte);
              if (nouvelle.ouverture.compareTo(nouvelle.fermeture) >= 0) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('L’heure de fermeture doit suivre l’heure d’ouverture.')),
                );
                return;
              }
              setState(() => _horaires[jour] = nouvelle);
            },
      child: Text(valeur, style: const TextStyle(fontWeight: FontWeight.bold)),
    );
  }
}
