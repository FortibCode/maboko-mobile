import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/localisation/service_position.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/maboko_theme.dart';
import '../../../core/widgets/etats.dart';
import '../data/course_repository.dart';
import '../models/course.dart';
import 'suivi_course_screen.dart';
import 'widgets_carte.dart';

/// Réservation d'une course (§5.1.8) :
/// - point de départ & destination
/// - choix entre moto et voiture
/// - heure de la course (maintenant ou heure choisie)
/// - prix libre choisi et publié par le client (plus de calcul automatique).
class ReservationCourseScreen extends StatefulWidget {
  const ReservationCourseScreen({super.key, this.suiteDe});

  /// Double course : la nouvelle course part de l'arrivée de celle-ci, avec
  /// le même chauffeur et un nouveau prix proposé par le client.
  final Course? suiteDe;

  @override
  State<ReservationCourseScreen> createState() => _ReservationCourseScreenState();
}

class _ReservationCourseScreenState extends State<ReservationCourseScreen> {
  static const _repository = CourseRepository();

  /// Centre de Brazzaville, utilisé tant que la position réelle est inconnue.
  static const _brazzaville = LatLng(-4.2634, 15.2429);

  final _controleurCarte = MapController();
  final _adresseDepart = TextEditingController(text: 'Ma position');
  final _adresseArrivee = TextEditingController();
  final _prixCtrl = TextEditingController();

  LatLng? _depart;
  LatLng? _arrivee;
  String _typeVehicule = 'moto';
  DateTime? _heureSouhaitee;

  bool _localisationEnCours = true;
  bool _reservationEnCours = false;
  String? _messageLocalisation;

  bool get _estSuite => widget.suiteDe != null;

  @override
  void initState() {
    super.initState();

    final suite = widget.suiteDe;
    if (suite != null) {
      // Le départ est l'arrivée de la course en cours : rien à localiser.
      _depart = LatLng(suite.arrivee.latitude, suite.arrivee.longitude);
      _adresseDepart.text = suite.arrivee.adresse.isEmpty ? 'Fin de la course précédente' : suite.arrivee.adresse;
      _typeVehicule = suite.typeVehicule;
      _localisationEnCours = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _controleurCarte.move(_depart!, 14);
      });
    } else {
      _localiser();
    }

    _prixCtrl.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _adresseDepart.dispose();
    _adresseArrivee.dispose();
    _prixCtrl.dispose();
    super.dispose();
  }

  Future<void> _localiser() async {
    final position = await ServicePosition.actuelle();

    if (!mounted) return;

    setState(() {
      _localisationEnCours = false;
      if (position == null) {
        _messageLocalisation = 'Position indisponible. Touchez la carte pour '
            'indiquer votre point de départ.';
      } else {
        _depart = LatLng(position.latitude, position.longitude);
      }
    });

    if (_depart != null) _controleurCarte.move(_depart!, 15);
  }

  /// Premier appui : le départ si la position est inconnue. Sinon la destination.
  void _pointChoisi(LatLng point) {
    setState(() {
      if (_depart == null) {
        _depart = point;
        _messageLocalisation = null;
      } else {
        _arrivee = point;
        if (_adresseArrivee.text.trim().isEmpty) {
          _adresseArrivee.text = 'Point sur la carte';
        }
      }
    });
  }

  Future<void> _choisirHeure() async {
    final maintenant = DateTime.now();
    final heure = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_heureSouhaitee ?? maintenant.add(const Duration(minutes: 15))),
      helpText: 'Heure souhaitée pour la course',
    );

    if (heure == null || !mounted) return;

    var candidate = DateTime(
      maintenant.year,
      maintenant.month,
      maintenant.day,
      heure.hour,
      heure.minute,
    );

    // Si l'heure choisie est déjà passée aujourd'hui, on la planifie pour demain.
    if (candidate.isBefore(maintenant)) {
      candidate = candidate.add(const Duration(days: 1));
    }

    setState(() => _heureSouhaitee = candidate);
  }

  String _libelleHeure(DateTime h) {
    final maintenant = DateTime.now();
    final hh = h.hour.toString().padLeft(2, '0');
    final mm = h.minute.toString().padLeft(2, '0');
    if (h.year == maintenant.year && h.month == maintenant.month && h.day == maintenant.day) {
      return 'Aujourd’hui à $hh:$mm';
    }
    return 'Demain à $hh:$mm';
  }

  double? get _prixSaisi {
    final brut = _prixCtrl.text.replaceAll(' ', '').trim();
    return double.tryParse(brut);
  }

  Future<void> _reserver() async {
    if (_depart == null || _arrivee == null) {
      _informer('Indiquez votre destination sur la carte.', MabokoCouleurs.danger);
      return;
    }

    final prix = _prixSaisi;
    if (prix == null || prix < 100) {
      _informer('Proposez votre prix (minimum 100 FCFA).', MabokoCouleurs.danger);
      return;
    }

    setState(() => _reservationEnCours = true);

    if (_estSuite) return _proposerSuite(prix);

    try {
      final resultat = await _repository.reserver(
        lieuDepart: _adresseDepart.text.trim().isEmpty ? 'Ma position' : _adresseDepart.text.trim(),
        lieuArrivee: _adresseArrivee.text.trim().isEmpty ? 'Destination' : _adresseArrivee.text.trim(),
        departLat: _depart!.latitude,
        departLng: _depart!.longitude,
        arriveeLat: _arrivee!.latitude,
        arriveeLng: _arrivee!.longitude,
        typeVehicule: _typeVehicule,
        prixClient: prix,
        heureSouhaitee: _heureSouhaitee,
      );

      if (!mounted) return;
      setState(() => _reservationEnCours = false);

      if (resultat.chauffeursContactes == 0) {
        _informer(
          'Aucun chauffeur disponible pour le moment. Réessayez dans quelques minutes.',
          MabokoCouleurs.accent,
        );
      }

      await Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => SuiviCourseScreen(courseId: resultat.course.id)),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _reservationEnCours = false);
      _informer(e.message, MabokoCouleurs.danger);
    }
  }

  /// Double course : même chauffeur, nouveau trajet, nouveau prix.
  Future<void> _proposerSuite(double prix) async {
    try {
      final resultat = await _repository.continuer(
        courseId: widget.suiteDe!.id,
        lieuDepart: _adresseDepart.text.trim(),
        departLat: _depart!.latitude,
        departLng: _depart!.longitude,
        lieuArrivee: _adresseArrivee.text.trim().isEmpty ? 'Destination' : _adresseArrivee.text.trim(),
        arriveeLat: _arrivee!.latitude,
        arriveeLng: _arrivee!.longitude,
        prixClient: prix,
        heureSouhaitee: _heureSouhaitee,
      );
      if (!mounted) return;
      setState(() => _reservationEnCours = false);
      _informer(resultat.message, MabokoCouleurs.succes);

      await Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => SuiviCourseScreen(courseId: resultat.course.id)),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _reservationEnCours = false);
      _informer(e.message, MabokoCouleurs.danger);
    }
  }

  void _informer(String message, Color couleur) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: couleur),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.fondMaboko,
      appBar: AppBar(
        title: Text(_estSuite ? 'Continuer avec ce chauffeur' : 'Allô Chauffeur'),
        backgroundColor: MabokoCouleurs.secondaire,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.my_location),
            tooltip: 'Recentrer sur ma position',
            onPressed: _localiser,
          ),
        ],
      ),
      body: _localisationEnCours
          ? const ChargementEnCours(message: 'Recherche de votre position…')
          : Column(
              children: [
                Expanded(child: _carte()),
                _panneau(),
              ],
            ),
    );
  }

  Widget _carte() {
    final marqueurs = <Marker>[
      if (_depart != null)
        marqueurMaboko(
          point: _depart!,
          icone: Icons.trip_origin,
          couleur: MabokoCouleurs.principale,
          etiquette: 'Départ',
        ),
      if (_arrivee != null)
        marqueurMaboko(
          point: _arrivee!,
          icone: Icons.place,
          couleur: MabokoCouleurs.secondaire,
          etiquette: 'Destination',
        ),
    ];

    return Stack(
      children: [
        CarteMaboko(
          controleur: _controleurCarte,
          centre: _depart ?? _brazzaville,
          marqueurs: marqueurs,
          trace: [if (_depart != null) _depart!, if (_arrivee != null) _arrivee!],
          onTap: _pointChoisi,
        ),
        if (_messageLocalisation != null || _arrivee == null)
          Positioned(
            top: 12,
            left: 16,
            right: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: context.surfaceMaboko,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 8)],
              ),
              child: Row(
                children: [
                  const Icon(Icons.touch_app_outlined, size: 18, color: MabokoCouleurs.secondaire),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _messageLocalisation ?? 'Touchez la carte pour choisir votre destination.',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _panneau() {
    final pret = _arrivee != null && _prixSaisi != null && _prixSaisi! >= 100;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: context.surfaceMaboko,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 12)],
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _champAdresse(_adresseDepart, 'Départ', Icons.trip_origin, MabokoCouleurs.principale),
            const SizedBox(height: 8),
            _champAdresse(_adresseArrivee, 'Destination', Icons.place, MabokoCouleurs.secondaire),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _prixCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    decoration: InputDecoration(
                      labelText: 'Votre prix (FCFA) *',
                      hintText: 'Ex. : 1500',
                      prefixIcon: const Icon(Icons.payments_outlined, color: MabokoCouleurs.secondaire, size: 20),
                      suffixText: 'FCFA',
                      isDense: true,
                      filled: true,
                      fillColor: context.teinteMaboko,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: _choisirHeure,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                    decoration: BoxDecoration(
                      color: _heureSouhaitee != null
                          ? MabokoCouleurs.secondaire.withValues(alpha: 0.14)
                          : context.teinteMaboko,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _heureSouhaitee != null ? MabokoCouleurs.secondaire : Colors.transparent,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.access_time_rounded,
                          size: 18,
                          color: _heureSouhaitee != null
                              ? MabokoCouleurs.secondaire
                              : context.texteSecondaireMaboko,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _heureSouhaitee == null ? 'Maintenant' : _libelleHeure(_heureSouhaitee!),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: _heureSouhaitee != null ? MabokoCouleurs.secondaire : null,
                          ),
                        ),
                        if (_heureSouhaitee != null) ...[
                          const SizedBox(width: 4),
                          GestureDetector(
                            onTap: () => setState(() => _heureSouhaitee = null),
                            child: const Icon(Icons.close, size: 15, color: MabokoCouleurs.secondaire),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Double course : même chauffeur, donc même véhicule.
            if (!_estSuite)
              Row(
                children: [
                  Expanded(child: _choixVehicule('moto', 'Moto', Icons.two_wheeler)),
                  const SizedBox(width: 10),
                  Expanded(child: _choixVehicule('voiture', 'Voiture', Icons.directions_car)),
                ],
              )
            else
              Text(
                'Même chauffeur, même véhicule. Touchez la carte pour la nouvelle destination '
                'et proposez votre prix.',
                style: TextStyle(fontSize: 12.5, color: context.texteSecondaireMaboko),
              ),
            const SizedBox(height: 14),
            SizedBox(
              height: 52,
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _reservationEnCours || !pret ? null : _reserver,
                icon: _reservationEnCours
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.2),
                      )
                    : const Icon(Icons.local_taxi_rounded),
                label: Text(
                  _reservationEnCours
                      ? 'Publication…'
                      : (_estSuite ? 'Proposer la suite au chauffeur' : 'Publier la course'),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: MabokoCouleurs.secondaire,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: context.bordureMaboko,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _champAdresse(TextEditingController controleur, String libelle, IconData icone, Color couleur) {
    return TextField(
      controller: controleur,
      style: const TextStyle(fontSize: 14),
      decoration: InputDecoration(
        labelText: libelle,
        prefixIcon: Icon(icone, color: couleur, size: 20),
        isDense: true,
        filled: true,
        fillColor: context.teinteMaboko,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  Widget _choixVehicule(String valeur, String libelle, IconData icone) {
    final actif = _typeVehicule == valeur;

    return InkWell(
      onTap: () => setState(() => _typeVehicule = valeur),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: actif ? MabokoCouleurs.secondaire.withValues(alpha: 0.12) : context.teinteMaboko,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: actif ? MabokoCouleurs.secondaire : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Column(
          children: [
            Icon(icone, color: actif ? MabokoCouleurs.secondaire : context.texteSecondaireMaboko),
            const SizedBox(height: 4),
            Text(
              libelle,
              style: TextStyle(
                fontSize: 13,
                fontWeight: actif ? FontWeight.bold : FontWeight.w500,
                color: actif ? MabokoCouleurs.secondaire : MabokoCouleurs.principale,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
