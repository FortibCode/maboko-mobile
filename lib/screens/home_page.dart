import 'package:flutter/material.dart';

import '../core/theme/maboko_theme.dart';
import '../core/network/api_exception.dart';
import '../core/network/api.dart';
import '../features/abonnement/ui/abonnement_screen.dart';
import '../features/demandes/ui/demandes_screen.dart';
import '../features/courses/ui/historique_courses_screen.dart';
import '../features/courses/ui/reservation_course_screen.dart';
import '../features/fil/data/fil_repository.dart';
import '../features/fil/models/publication.dart';
import '../features/fil/ui/creer_story_screen.dart';
import '../features/fil/ui/fil_screen.dart';
import '../features/fil/ui/abonnements_screen.dart';
import '../features/fil/ui/profil_public_screen.dart';
import '../features/fil/ui/publier_post_screen.dart';
import '../features/identite/ui/verification_identite_screen.dart';
import '../features/messagerie/ui/conversations_screen.dart';
import '../features/metiers/data/metier_repository.dart';
import '../features/metiers/models/metier.dart';
import '../features/metiers/ui/explorer_screen.dart';
import '../features/metiers/ui/visuel_metier.dart';
import '../features/artisans/ui/artisans_par_metier_screen.dart';
import '../features/tableau_bord/data/tableau_bord_repository.dart';
import '../core/widgets/choix_photo.dart';
import '../core/session/role_utilisateur.dart';
import '../features/artisans/ui/favoris_screen.dart';
import '../features/notifications/ui/notifications_screen.dart';
import '../core/widgets/photo_profil.dart';
import '../features/compte/data/profil_repository.dart';
import '../features/tableau_bord/models/tableau_bord.dart';
import '../features/tableau_bord/ui/tableau_bord_artisan_screen.dart';
import 'portfolio_screen.dart';
import '../services/storage_service.dart';
import '../features/compte/data/google_auth.dart';
import '../features/notifications/data/notification_repository.dart';
import '../features/publicite/ui/dialog_publicite_active.dart';
import 'tiroir_navigation.dart';
import '../main.dart' show controleurTheme;
import '../features/compte/ui/moyens_paiement_screen.dart';
import '../core/widgets/carte_pressable.dart';
import '../core/widgets/bandeau_alerte.dart';

// ⬇️⬇️ IMPORTS — Role CLIENT ⬇️⬇️
import '../features/compte/ui/mes_avis_screen.dart';
import 'parametres_data_screen.dart';
import 'enregistrements_screen.dart';
import 'aide_support_screen.dart';
import 'accessibilite_screen.dart';
import 'journal_personnel_screen.dart';
import 'confidentialite_screen.dart';
// ⬆️⬆️ FIN IMPORTS CLIENT ⬆️⬆️

// ⬇️⬇️ IMPORTS — Role ARTISAN ⬇️⬇️
import '../features/artisans/ui/avis_recus_screen.dart';
import '../features/artisans/ui/mes_documents_screen.dart';
import '../features/artisans/ui/mode_samedi_screen.dart';
import '../features/artisans/ui/rappels_relances_screen.dart';
import '../features/boutiques/data/boutique_repository.dart';
import '../features/boutiques/models/boutique.dart';
import '../features/boutiques/ui/annuaire_boutiques_screen.dart';
import '../features/boutiques/ui/fiche_boutique_screen.dart';
import '../features/artisans/ui/reseau_entraide_screen.dart';
import '../features/artisans/ui/paiements_revenus_screen.dart';
import '../features/artisans/ui/mes_stories_screen.dart';
import '../features/compte/ui/selecteur_comptes.dart';
// ⬆️⬆️ FIN IMPORTS ARTISAN ⬆️⬆️

class HomePage extends StatefulWidget {
  final String avatarName;
  final String userRole;

  const HomePage({
    super.key,
    required this.avatarName,
    this.userRole = 'client',
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const _tableauBord = TableauBordRepository();

  int _currentIndex = 0;

  TableauBord? _bord;
  ProfilUtilisateur? _profil;
  List<Metier> _metiers = const [];

  final GlobalKey<ScaffoldState> _cleEchafaudage = GlobalKey<ScaffoldState>();

  int _notificationsNonLues = 0;
  bool _envoiPhoto = false;

  /// Vrai quand j'ai au moins une story en ligne : allume le cercle vert
  /// autour de ma photo, comme sur Instagram.
  bool _storyEnLigne = false;

  /// Fiche de ma boutique, quand le compte ouvert est un compte Boutique.
  Boutique? _maBoutique;

  RoleMaboko get _role => RoleMaboko.depuis(widget.userRole);

  /// Artisans et boutiques passent d'un compte à l'autre, comme sur Instagram.
  bool get _multiComptes => _role.estArtisan || _role.estBoutique;

  @override
  void initState() {
    super.initState();
    if (_role.estBoutique) _chargerMaBoutique();
    _chargerTableauBord();
    _chargerProfil();
    _chargerMetiers();
    _chargerNotifications();
    _chargerMaStory();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        DialogPubliciteActive.verifierEtAfficher(context);
      }
    });
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _chargerMetiers() async {
    try {
      final liste = await const MetierRepository().lister();
      if (!mounted) return;
      setState(() => _metiers = liste.take(8).toList());
    } catch (_) {}
  }

  Future<void> _chargerMaStory() async {
    try {
      final stories = await const FilRepository().mesStories();
      if (!mounted) return;
      setState(() => _storyEnLigne = stories.isNotEmpty);
    } catch (_) {}
  }

  /// Ouvre la création de story puis rafraîchit le cercle vert.
  Future<void> _creerStory() async {
    final publiee = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const CreerStoryScreen()),
    );
    if (publiee == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Story publiée ! Elle restera visible 24 heures.'),
          backgroundColor: MabokoCouleurs.succes,
        ),
      );
      await _chargerMaStory();
    }
  }

  /// Bouton « Publier » de l'artisan : publication ou story, comme le « + »
  /// d'Instagram.
  Future<void> _choisirPublication() async {
    final choix = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: context.surfaceMaboko,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            ListTile(
              leading: const Icon(Icons.grid_on_rounded, color: MabokoCouleurs.secondaire),
              title: const Text('Publication'),
              subtitle: const Text('Photos d’une réalisation, visibles sur le fil'),
              onTap: () => Navigator.pop(ctx, 'post'),
            ),
            ListTile(
              leading: const Icon(Icons.auto_stories_rounded, color: MabokoCouleurs.succes),
              title: const Text('Story'),
              subtitle: const Text('Texte, photo ou vidéo, visible 24 heures'),
              onTap: () => Navigator.pop(ctx, 'story'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted) return;

    if (choix == 'story') {
      await _creerStory();
    } else if (choix == 'post') {
      final publie = await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (context) => const PublierPostScreen()),
      );
      if (publie == true && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Publication partagée sur le fil !'),
            backgroundColor: MabokoCouleurs.succes,
          ),
        );
      }
    }
  }

  Future<void> _chargerNotifications() async {
    try {
      final resultat = await const NotificationRepository().lister();
      if (!mounted) return;
      setState(() => _notificationsNonLues = resultat.nonLues);
    } catch (_) {}
  }

  Future<void> _chargerProfil() async {
    try {
      final profil = await const ProfilRepository().moi();
      if (!mounted) return;

      final bascule = await realignerSurLeServeur(
        context,
        roleServeur: profil.role,
        roleAffiche: RoleMaboko.depuis(widget.userRole),
        nom: profil.nomComplet.isNotEmpty ? profil.nomComplet : widget.avatarName,
      );
      if (bascule || !mounted) return;

      setState(() => _profil = profil);
    } catch (_) {}
  }

  Future<void> _changerPhoto() async {
    final photo = await choisirPhoto(context);
    if (photo == null || !mounted) return;

    setState(() => _envoiPhoto = true);

    try {
      final url = await const ProfilRepository().enregistrerPhoto(photo);
      if (!mounted) return;

      setState(() {
        _envoiPhoto = false;
        _profil = _profil == null
            ? null
            : ProfilUtilisateur(
                id: _profil!.id,
                nomComplet: _profil!.nomComplet,
                role: _profil!.role,
                avatarUrl: url,
                ville: _profil!.ville,
                quartier: _profil!.quartier,
                email: _profil!.email,
                telephone: _profil!.telephone,
              );
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Photo de profil mise à jour.'),
          backgroundColor: MabokoCouleurs.succes,
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _envoiPhoto = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: MabokoCouleurs.danger),
      );
    }
  }

  Future<void> _chargerMaBoutique() async {
    try {
      final boutique = await const BoutiqueRepository().maBoutique();
      if (!mounted) return;
      setState(() => _maBoutique = boutique);
    } catch (_) {}
  }

  /// Modifie la fiche de ma boutique, puis rafraîchit le bandeau d'état.
  Future<void> _modifierMaBoutique() async {
    var boutique = _maBoutique;
    if (boutique == null) {
      try {
        boutique = await const BoutiqueRepository().maBoutique();
      } on ApiException catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: MabokoCouleurs.danger),
        );
        return;
      }
    }
    if (!mounted) return;
    final modifiee = await Navigator.push<Boutique>(
      context,
      MaterialPageRoute(builder: (_) => FicheBoutiqueScreen(boutique: boutique)),
    );
    if (modifiee != null && mounted) setState(() => _maBoutique = modifiee);
  }

  Future<void> _chargerTableauBord() async {
    try {
      final bord = await _tableauBord.charger();
      if (!mounted) return;
      setState(() => _bord = bord);
    } on ApiException {
      // Ignoré : le tableau de bord est optionnel au chargement initial
    }
  }

  Future<void> _logout() async {
    await const GoogleAuth().deconnecter();
    await StorageService.clearToken();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
  }

  // 👇 MÉTHODE : SUPPRESSION DÉFINITIVE DU COMPTE 👇
  Future<void> _supprimerMonCompte() async {
    final mdpController = TextEditingController();

    final confirme = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer mon compte ?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Cette action est IRRÉVERSIBLE. Toutes vos données (profil, avis, missions, messages) seront définitivement perdues.',
              style: TextStyle(color: Colors.red),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: mdpController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Confirmez avec votre mot de passe',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Supprimer', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirme != true) return;
    if (mdpController.text.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mot de passe requis pour confirmer.'), backgroundColor: MabokoCouleurs.danger),
      );
      return;
    }

    try {
      await api.delete('/compte', corps: {
        'password': mdpController.text,
        'confirmation': true,
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Compte supprimé avec succès.'), backgroundColor: MabokoCouleurs.succes),
      );
      
      await _logout();
      
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur : $e'), backgroundColor: MabokoCouleurs.danger),
      );
    }
  }
  // 👆 FIN MÉTHODE 👆

  Future<void> _choisirLangue() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.surfaceMaboko,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: context.bordureMaboko,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Choisir la langue',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: context.texteFortMaboko,
              ),
            ),
            const SizedBox(height: 12),
            ListTile(
              leading: const Icon(Icons.language_rounded, color: MabokoCouleurs.secondaire),
              title: const Text('Français'),
              trailing: const Icon(Icons.check, color: MabokoCouleurs.succes, size: 20),
              onTap: () => Navigator.pop(ctx),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.language_rounded, color: MabokoCouleurs.secondaire),
              title: const Text('Lingala'),
              trailing: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: MabokoCouleurs.secondaire.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'À venir',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: MabokoCouleurs.secondaire,
                  ),
                ),
              ),
              onTap: () {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Lingala : Fonctionnalité à venir (bientôt disponible)'),
                    backgroundColor: MabokoCouleurs.secondaire,
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  String _getFormattedRoleLabel() {
    if (!RoleMaboko.depuis(widget.userRole).estArtisan) return "Client";
    String rawTrade = widget.userRole.replaceAll('artisan_', '').trim();
    if (rawTrade.isEmpty) return "Artisan";
    return rawTrade[0].toUpperCase() + rawTrade.substring(1);
  }

  Widget _barreHaut() {
    final sombre = controleurTheme.estSombre(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 8, 10, 4),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.menu_rounded),
            tooltip: 'Menu',
            onPressed: () => _cleEchafaudage.currentState?.openDrawer(),
          ),
          RichText(
            text: const TextSpan(
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold, fontFamily: 'serif'),
              children: [
                TextSpan(text: "mabok", style: TextStyle(color: MabokoCouleurs.secondaire)),
                TextSpan(text: "o", style: TextStyle(color: MabokoCouleurs.accent)),
              ],
            ),
          ),
          const Spacer(),
          IconButton(
            icon: const Icon(Icons.search_rounded),
            tooltip: 'Rechercher un métier ou un artisan',
            onPressed: () => setState(() => _currentIndex = 1),
          ),
          Stack(
            clipBehavior: Clip.none,
            children: [
              IconButton(
                icon: const Icon(Icons.notifications_none_rounded),
                tooltip: 'Notifications',
                onPressed: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const NotificationsScreen()),
                  );
                  await _chargerNotifications();
                },
              ),
              if (_notificationsNonLues > 0)
                Positioned(
                  right: 6,
                  top: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    constraints: const BoxConstraints(minWidth: 17),
                    decoration: BoxDecoration(
                      color: MabokoCouleurs.danger,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Theme.of(context).scaffoldBackgroundColor, width: 1.5),
                    ),
                    child: Text(
                      _notificationsNonLues > 99 ? '99+' : '$_notificationsNonLues',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          // Multi-comptes : accès direct depuis la barre, réservé aux artisans.
          if (_multiComptes)
            IconButton(
              icon: const Icon(Icons.switch_account_rounded, color: MabokoCouleurs.secondaire),
              tooltip: 'Changer ou ajouter un compte',
              onPressed: () => ouvrirSelecteurComptes(context),
            ),
          IconButton(
            icon: Icon(sombre ? Icons.light_mode_rounded : Icons.dark_mode_outlined),
            tooltip: sombre ? 'Passer en clair' : 'Passer en sombre',
            onPressed: () => controleurTheme.basculer(context),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 2),
            child: GestureDetector(
              onTap: _multiComptes
                  ? () => ouvrirSelecteurComptes(context)
                  : () => _cleEchafaudage.currentState?.openDrawer(),
              // Cercle vert pour la story (comme Instagram)
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _storyEnLigne ? MabokoCouleurs.succes : Colors.transparent,
                    width: 2,
                  ),
                ),
                child: PhotoProfil(
                  url: _profil?.avatarUrl,
                  nom: _profil?.nomComplet.isNotEmpty == true
                      ? _profil!.nomComplet
                      : widget.avatarName,
                  taille: 32,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final role = _role;
    final bool isClient = !role.estArtisan;
    final bool estBoutique = role.estBoutique;

    return Scaffold(
      key: _cleEchafaudage,
      drawer: TiroirNavigation(
        estClient: isClient,
        estBoutique: estBoutique,
        onMaBoutique: estBoutique ? _modifierMaBoutique : null,
        profil: _profil,
        nomSecours: widget.avatarName,
        onDeconnexion: _logout,
        onPhotoModifiee: _changerPhoto,
        onChangerCompte: _multiComptes ? () => ouvrirSelecteurComptes(context) : null,
      ),
      floatingActionButton: _currentIndex == 0
          ? FloatingActionButton.extended(
              onPressed: () async {
                if (isClient && !estBoutique) {
                  final publie = await Navigator.push<bool>(
                    context,
                    MaterialPageRoute(builder: (context) => const PublierPostScreen()),
                  );
                  if (publie == true && mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Publication partagée sur le fil !'),
                        backgroundColor: MabokoCouleurs.succes,
                      ),
                    );
                  }
                } else {
                  await _choisirPublication();
                }
              },
              backgroundColor: const Color(0xFFB35B28),
              icon: const Icon(Icons.add_a_photo, color: Colors.white),
              label: const Text("Publier", style: TextStyle(color: Colors.white)),
            )
          : null,
      body: SafeArea(
        child: IndexedStack(
          index: _currentIndex,
          children: [
            // 👇 LIGNE AJOUTÉE ICI : profil: _profil 👇
            FilScreen(
              profil: _profil,
              onMaStoryActive: (active) {
                if (active != _storyEnLigne) setState(() => _storyEnLigne = active);
              },
              enTete: Column(
                children: [
                  _barreHaut(),
                  if (estBoutique && _maBoutique != null && !_maBoutique!.estValidee)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
                      child: _bandeauEtatBoutique(_maBoutique!),
                    ),
                  if (_metiers.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 12, 2),
                      child: Row(
                        children: [
                          Text(
                            'Explorer par métier',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.bold,
                              color: Theme.of(context).textTheme.titleMedium?.color,
                            ),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: () => setState(() => _currentIndex = 1),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text(
                              'Tout voir',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: MabokoCouleurs.secondaire,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      height: 104,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.fromLTRB(20, 6, 28, 10),
                        itemCount: _metiers.length,
                        separatorBuilder: (contexte, index) => const SizedBox(width: 14),
                        itemBuilder: (contexte, i) => _CarteMetierAccueil(
                          metier: _metiers[i],
                          rang: i,
                        ),
                      ),
                    ),
                  ],
                  if (isClient)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                      child: CartePressable(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (context) => const ReservationCourseScreen()),
                        ),
                        echelle: 0.985,
                        child: Material(
                          color: MabokoCouleurs.accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: MabokoCouleurs.accent.withValues(alpha: 0.5)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.local_taxi_rounded, color: MabokoCouleurs.accent),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Allô Chauffeur',
                                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5)),
                                      Text('Moto ou voiture, près de chez vous',
                                          style: TextStyle(
                                              fontSize: 12, color: context.texteSecondaireMaboko)),
                                    ],
                                  ),
                                ),
                                const Icon(Icons.arrow_forward_ios, size: 14),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (!estBoutique) _carteEspaceBoutiques(),
                ],
              ),
            ),

            if (isClient)
              const ExplorerScreen()
            else
              const DemandesScreen(estArtisan: true),

            const ConversationsScreen(),

            SingleChildScrollView(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  
                  // Le bouton "+" sur la photo (Story)
                  _envoiPhoto
                      ? const SizedBox(
                          width: 90,
                          height: 90,
                          child: Center(
                            child: CircularProgressIndicator(color: MabokoCouleurs.secondaire),
                          ),
                        )
                      : Stack(
                          alignment: Alignment.bottomRight,
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: !isClient && _storyEnLigne
                                      ? MabokoCouleurs.succes
                                      : Colors.transparent,
                                  width: 3,
                                ),
                              ),
                              child: PhotoProfil(
                                url: _profil?.avatarUrl,
                                nom: _profil?.nomComplet.isNotEmpty == true
                                    ? _profil!.nomComplet
                                    : widget.avatarName,
                                onModifier: _changerPhoto,
                              ),
                            ),
                            Positioned(
                              bottom: -10,
                              right: 55,
                              child: GestureDetector(
                                onTap: () async {
                                  if (isClient) {
                                    final publie = await Navigator.push<bool>(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) => const PublierPostScreen(),
                                      ),
                                    );
                                    if (publie == true && mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text('Publication partagée sur le fil !'),
                                          backgroundColor: MabokoCouleurs.succes,
                                        ),
                                      );
                                    }
                                  } else {
                                    await _creerStory();
                                  }
                                },
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: MabokoCouleurs.secondaire,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Colors.white, width: 2),
                                  ),
                                  child: const Icon(Icons.add, color: Colors.white, size: 20),
                                ),
                              ),
                            ),
                          ],
                        ),
                  
                  const SizedBox(height: 15),
                  Text(
                    widget.avatarName,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    estBoutique
                        ? "Boutique • ${_maBoutique?.categorie ?? 'Matériaux'}"
                        : isClient
                            ? (_profil?.localisation ?? "Localisation non renseignée")
                            : "Artisan • ${_getFormattedRoleLabel()}",
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFFB35B28),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 25),

                  if (!isClient && _bord?.estRefuse == true) ...[
                    BandeauAlerte.refus(
                      motif: _bord?.motifRefus,
                      libelleAction: 'Voir mon activité',
                      onAction: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const TableauBordArtisanScreen()),
                        );
                        await _chargerTableauBord();
                      },
                    ),
                    const SizedBox(height: 16),
                  ],
                  _carteMatricule(),

                  if (estBoutique) ...[
                    if (_maBoutique != null) _bandeauEtatBoutique(_maBoutique!),
                    const SizedBox(height: 20),
                  ] else if (isClient) ...[
                    Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const DemandesScreen(estArtisan: false),
                                ),
                              );
                            },
                            child: _buildClientStatCard(_compteur(_bord?.compteurs.total), "Demandes", Icons.business_outlined, MabokoCouleurs.secondaire),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: GestureDetector(
                            onTap: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => const FavorisScreen()),
                              );
                              await _chargerTableauBord();
                            },
                            child: _buildClientStatCard(_compteur(_bord?.favoris), "Favoris", Icons.favorite, Colors.red),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => const MesAvisScreen()),
                              );
                            },
                            child: _buildClientStatCard(_compteur(_bord?.avisDeposes), "Avis donnés", Icons.star, Colors.amber.shade700),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                  ] else ...[
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: context.surfaceMaboko,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.orange.withValues(alpha: 0.2)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _buildStatItem("Missions", _compteur(_bord?.compteurs.terminees)),
                          _buildStatItem("En attente", _compteur(_bord?.compteurs.enAttente)),
                          _buildStatItem(
                            "Note",
                            _bord == null
                                ? "—"
                                : (_bord!.nbAvis == 0 ? "—" : _bord!.noteMoyenne.toStringAsFixed(1)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],

                  Container(
                    decoration: BoxDecoration(
                      color: context.surfaceMaboko,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.orange.withValues(alpha: 0.2)),
                    ),
                    child: estBoutique
                        ? _buildBoutiqueProfileMenu()
                        : isClient
                            ? _buildClientProfileMenu()
                            : _buildArtisanProfileMenu(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        type: BottomNavigationBarType.fixed,
        selectedItemColor: const Color(0xFFB35B28),
        items: [
          const BottomNavigationBarItem(icon: Icon(Icons.home_outlined), label: "Accueil"),
          if (isClient)
            const BottomNavigationBarItem(icon: Icon(Icons.grid_view), label: "Découvrir")
          else
            const BottomNavigationBarItem(
                icon: Icon(Icons.assignment_outlined), label: "Missions"),
          const BottomNavigationBarItem(icon: Icon(Icons.chat_bubble_outline), label: "Messages"),
          const BottomNavigationBarItem(icon: Icon(Icons.person_outline), label: "Profil"),
        ],
      ),
    );
  }

  String _compteur(int? valeur) => valeur?.toString() ?? '—';

  Widget _buildClientStatCard(String value, String label, IconData icon, Color iconColor) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: context.surfaceMaboko,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.orange.withValues(alpha: 0.2)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(icon, color: iconColor, size: 22),
          const SizedBox(height: 8),
          Text(value,
              style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: Theme.of(context).textTheme.titleLarge?.color)),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(fontSize: 11, color: Colors.grey.shade600), textAlign: TextAlign.center),
        ],
      ),
    );
  }

  Widget _buildClientProfileMenu() {
    return Column(
      children: [
        _buildMenuItem(Icons.add_box_outlined, "Partager un post", onTap: () async {
          final publie = await Navigator.push<bool>(
            context,
            MaterialPageRoute(builder: (context) => const PublierPostScreen()),
          );
          if (publie == true && mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Publication partagée sur le fil !'),
                backgroundColor: MabokoCouleurs.succes,
              ),
            );
          }
        }),
        _buildMenuItem(Icons.photo_library_outlined, "Mes publications", onTap: () {
          final auteur = AuteurPublication(
            id: _profil?.id ?? 0,
            nomComplet: _profil?.nomComplet.isNotEmpty == true ? _profil!.nomComplet : widget.avatarName,
            avatarUrl: _profil?.avatarUrl,
            role: _profil?.role ?? 'client',
          );
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ProfilPublicScreen(auteur: auteur, estMonProfil: true),
            ),
          );
        }),
        _buildMenuItem(Icons.people_alt_outlined, "Abonnés et abonnements", onTap: () {
          final id = _profil?.id;
          if (id == null) return;
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => AbonnementsScreen(
                utilisateurId: id,
                nom: _profil?.matricule ?? widget.avatarName,
                ongletAbonnements: true,
                estMoi: true,
              ),
            ),
          );
        }),
        _buildMenuItem(Icons.business_outlined, "Mes demandes & missions", onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const DemandesScreen(estArtisan: false)),
          );
        }),
        _buildMenuItem(Icons.favorite_border, "Mes artisans de confiance", onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const FavorisScreen()),
          );
          await _chargerTableauBord();
        }),
        _buildMenuItem(Icons.local_taxi_outlined, "Mes courses Allô Chauffeur", onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const HistoriqueCoursesScreen()),
          );
        }),
        _buildMenuItem(Icons.account_balance_wallet_outlined, "Moyens de paiement", onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const MoyensPaiementScreen()),
          );
        }),
        _buildMenuItem(Icons.star_outline_rounded, "Mes avis", onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const MesAvisScreen()),
          );
        }),
        _buildMenuItem(Icons.bookmark_border_rounded, "Mes enregistrements", onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const EnregistrementsScreen()),
          );
        }),
        _buildMenuItem(Icons.storefront_outlined, "Boutiques et matériaux", onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const AnnuaireBoutiquesScreen()),
          );
        }),
        _buildMenuItem(Icons.menu_book_outlined, "Mon journal personnel", onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const JournalPersonnelScreen()),
          );
        }),
        _buildMenuItem(Icons.notifications_none, "Notifications", onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const NotificationsScreen()),
          );
        }),
        _buildMenuItem(Icons.data_saver_on_outlined, "Paramètres data", onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const ParametresDataScreen()),
          );
        }),
        _buildMenuItem(Icons.language_outlined, "Langue", onTap: _choisirLangue),
        _buildMenuItem(Icons.accessibility_new_rounded, "Accessibilité", onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const AccessibiliteScreen()),
          );
        }),
        _buildMenuItem(Icons.lock_outline_rounded, "Confidentialité", onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const ConfidentialiteScreen()),
          );
        }),
        _buildMenuItem(Icons.support_agent_rounded, "Aide et support", onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const AideSupportScreen()),
          );
        }),
        const Divider(height: 1),
        _buildMenuItem(
          Icons.delete_forever,
          "Supprimer mon compte",
          onTap: _supprimerMonCompte,
        ),
        const Divider(height: 1),
        ListTile(
          leading: const Icon(Icons.logout_rounded, color: Colors.red),
          title: const Text("Se déconnecter", style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
          trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.red),
          onTap: _logout,
        ),
      ],
    );
  }

  Widget _buildArtisanProfileMenu() {
    return Column(
      children: [
        _buildMenuItem(Icons.add_box_outlined, "Partager un post", onTap: () async {
          final publie = await Navigator.push<bool>(
            context,
            MaterialPageRoute(builder: (context) => const PublierPostScreen()),
          );
          if (publie == true && mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Publication partagée sur le fil !'),
                backgroundColor: MabokoCouleurs.succes,
              ),
            );
          }
        }),
        _buildMenuItem(Icons.photo_library_outlined, "Mes publications", onTap: () {
          final auteur = AuteurPublication(
            id: _profil?.id ?? 0,
            nomComplet: _profil?.nomComplet.isNotEmpty == true ? _profil!.nomComplet : widget.avatarName,
            avatarUrl: _profil?.avatarUrl,
            role: _profil?.role ?? 'client',
          );
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ProfilPublicScreen(auteur: auteur, estMonProfil: true),
            ),
          );
        }),
        _buildMenuItem(Icons.people_alt_outlined, "Abonnés et abonnements", onTap: () {
          final id = _profil?.id;
          if (id == null) return;
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => AbonnementsScreen(
                utilisateurId: id,
                nom: _profil?.matricule ?? widget.avatarName,
                ongletAbonnements: true,
                estMoi: true,
              ),
            ),
          );
        }),
        _buildMenuItem(Icons.auto_stories_outlined, "Mes stories", onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const MesStoriesScreen()),
          );
          await _chargerMaStory();
        }),
        _buildMenuItem(Icons.assignment_outlined, "Missions reçues", onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const DemandesScreen(estArtisan: true)),
          );
        }),
        _buildMenuItem(Icons.business_center_rounded, "Mon activité", onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const TableauBordArtisanScreen()),
          );
          await _chargerTableauBord();
        }),
        _buildMenuItem(Icons.account_balance_wallet_rounded, "Paiements et revenus", onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const PaiementsRevenusScreen()),
          );
        }),
        _buildMenuItem(Icons.check_circle_outline_rounded, "Rappels et relances", onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const RappelsRelancesScreen()),
          );
        }),
        _buildMenuItem(Icons.add_business_outlined, "Ma boutique", onTap: () => ouvrirMaBoutique(context)),
        _buildMenuItem(Icons.storefront_outlined, "Boutiques et matériaux", onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const AnnuaireBoutiquesScreen()),
          );
        }),
        _buildMenuItem(Icons.star_outline_rounded, "Avis reçus", onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const AvisRecusScreen()),
          );
        }),
        _buildMenuItem(Icons.photo_library_rounded, "Mon Portfolio", onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const PortfolioScreen()),
          );
        }),
        _buildMenuItem(Icons.folder_open_rounded, "Mes documents", onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const MesDocumentsScreen()),
          );
        }),
        _buildMenuItem(Icons.verified_user_outlined, "Vérifier mon identité", onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const VerificationIdentiteScreen()),
          );
        }),
        _buildMenuItem(Icons.star_rounded, "Mon Abonnement", onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const AbonnementScreen()),
          );
        }),
        _buildMenuItem(Icons.work_outline, "Mode samedi", onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const ModeSamediScreen()),
          );
        }),
        _buildMenuItem(Icons.group_outlined, "Réseau d’entraide", onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const ReseauEntraideScreen()),
          );
        }),
        _buildMenuItem(Icons.notifications_none, "Notifications", onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const NotificationsScreen()),
          );
        }),
        _buildMenuItem(Icons.storage_rounded, "Paramètres data", onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const ParametresDataScreen()),
          );
        }),
        _buildMenuItem(Icons.language_rounded, "Langue", onTap: _choisirLangue),
        _buildMenuItem(Icons.accessibility_rounded, "Accessibilité", onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const AccessibiliteScreen()),
          );
        }),
        _buildMenuItem(Icons.support_agent_rounded, "Aide et support", onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const AideSupportScreen()),
          );
        }),
        const Divider(height: 1),
        // Multi-comptes : même sélecteur que dans le tiroir.
        _buildMenuItem(
          Icons.switch_account_rounded,
          "Changer de compte",
          onTap: () => ouvrirSelecteurComptes(context),
        ),
        _buildMenuItem(
          Icons.switch_account_rounded,
          "Changer de compte",
          onTap: () => ouvrirSelecteurComptes(context),
        ),
        _buildMenuItem(
          Icons.delete_forever,
          "Supprimer mon compte",
          onTap: _supprimerMonCompte,
        ),
        const Divider(height: 1),
        ListTile(
          leading: const Icon(Icons.logout_rounded, color: Colors.red),
          title: const Text("Se déconnecter",
              style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
          trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.red),
          onTap: _logout,
        ),
      ],
    );
  }

  Widget _carteMatricule() {
    final profil = _profil;
    final matricule = profil?.matricule;
    if (profil == null || matricule == null) return const SizedBox.shrink();

    final role = RoleMaboko.depuis(profil.role);
    final libelleRole = role.estBoutique
        ? 'Boutique Maboko'
        : role.estArtisan
        ? 'Artisan Maboko'
        : role.estChauffeur
            ? 'Chauffeur Maboko'
            : 'Client Maboko';

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [MabokoCouleurs.principale, MabokoCouleurs.secondaire],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: MabokoCouleurs.principale.withValues(alpha: 0.3),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'CARTE MABOKO',
                style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 2),
              ),
              Icon(Icons.verified_user_rounded, color: MabokoCouleurs.accent, size: 24),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            profil.nomComplet.isEmpty ? widget.avatarName : profil.nomComplet,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(libelleRole, style: const TextStyle(color: Colors.white70, fontSize: 14)),
          const SizedBox(height: 24),
          SelectableText(
            matricule,
            style: const TextStyle(
              color: MabokoCouleurs.accent,
              fontSize: 18,
              fontWeight: FontWeight.bold,
              letterSpacing: 3,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }

  /// Espace « Boutiques » de l'accueil, sur le modèle de la carte Allô Chauffeur.
  Widget _carteEspaceBoutiques() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: CartePressable(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const AnnuaireBoutiquesScreen()),
        ),
        echelle: 0.985,
        child: Material(
          color: MabokoCouleurs.secondaire.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: MabokoCouleurs.secondaire.withValues(alpha: 0.4)),
            ),
            child: Row(
              children: [
                const Icon(Icons.storefront_rounded, color: MabokoCouleurs.secondaire),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Boutiques & matériaux',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5)),
                      Text('Quincailleries, bois, peinture… près de chez vous',
                          style: TextStyle(fontSize: 12, color: context.texteSecondaireMaboko)),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_ios, size: 14),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// État de ma boutique : en attente, refusée (avec motif) ou en ligne.
  Widget _bandeauEtatBoutique(Boutique boutique) {
    final (couleur, icone, titre, texte) = boutique.estValidee
        ? (
            MabokoCouleurs.succes,
            Icons.verified_rounded,
            'Boutique en ligne',
            'Visible de tous : fil, profil et espace Boutiques.',
          )
        : boutique.estRefusee
            ? (
                MabokoCouleurs.danger,
                Icons.error_outline_rounded,
                'Boutique refusée',
                '${boutique.motifRefus ?? 'Motif non précisé.'}\nCorrigez la fiche pour la renvoyer en validation.',
              )
            : (
                MabokoCouleurs.accent,
                Icons.hourglass_top_rounded,
                'En attente de validation',
                'L’équipe Maboko vérifie votre boutique. Vous pourrez publier dès sa validation.',
              );

    return Material(
      color: couleur.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: _modifierMaBoutique,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: couleur.withValues(alpha: 0.45)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icone, color: couleur),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(titre, style: TextStyle(fontWeight: FontWeight.bold, color: couleur)),
                    const SizedBox(height: 2),
                    Text(texte, style: const TextStyle(fontSize: 12.5, height: 1.35)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Menu du compte Boutique : publier comme un artisan, gérer la fiche.
  Widget _buildBoutiqueProfileMenu() {
    return Column(
      children: [
        _buildMenuItem(Icons.add_box_outlined, "Publier une photo ou une vidéo", onTap: _choisirPublication),
        _buildMenuItem(Icons.photo_library_outlined, "Ma vitrine (mes publications)", onTap: () {
          final auteur = AuteurPublication(
            id: _profil?.id ?? 0,
            nomComplet: _profil?.nomComplet.isNotEmpty == true ? _profil!.nomComplet : widget.avatarName,
            avatarUrl: _profil?.avatarUrl,
            role: 'boutique',
          );
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => ProfilPublicScreen(auteur: auteur, estMonProfil: true)),
          );
        }),
        _buildMenuItem(Icons.storefront_outlined, "Ma boutique (fiche, horaires, contact)", onTap: _modifierMaBoutique),
        _buildMenuItem(Icons.people_alt_outlined, "Abonnés et abonnements", onTap: () {
          final id = _profil?.id;
          if (id == null) return;
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => AbonnementsScreen(
                utilisateurId: id,
                nom: _profil?.matricule ?? widget.avatarName,
                estMoi: true,
              ),
            ),
          );
        }),
        _buildMenuItem(Icons.auto_stories_outlined, "Mes stories", onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const MesStoriesScreen()),
          );
          await _chargerMaStory();
        }),
        _buildMenuItem(Icons.notifications_none, "Notifications", onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const NotificationsScreen()),
          );
        }),
        _buildMenuItem(Icons.support_agent_rounded, "Aide et support", onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const AideSupportScreen()),
          );
        }),
        const Divider(height: 1),
        _buildMenuItem(
          Icons.switch_account_rounded,
          "Revenir à mon compte artisan",
          onTap: () => ouvrirSelecteurComptes(context),
        ),
        const Divider(height: 1),
        ListTile(
          leading: const Icon(Icons.logout_rounded, color: Colors.red),
          title: const Text("Se déconnecter", style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
          trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.red),
          onTap: _logout,
        ),
      ],
    );
  }

  Widget _buildMenuItem(IconData icon, String title, {VoidCallback? onTap}) {
    return Column(
      children: [
        ListTile(
          leading: Icon(icon, color: const Color(0xFFB35B28), size: 22),
          title: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
          trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey),
          onTap: onTap ?? () {},
        ),
        const Divider(height: 1, indent: 16, endIndent: 16),
      ],
    );
  }

  Widget _buildStatItem(String label, String value) {
    return Column(
      children: [
        Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
      ],
    );
  }
}

class _CarteMetierAccueil extends StatelessWidget {
  const _CarteMetierAccueil({required this.metier, required this.rang});

  final Metier metier;
  final int rang;

  @override
  Widget build(BuildContext context) {
    final sombre = Theme.of(context).brightness == Brightness.dark;

    return ApparitionDecalee(
      rang: rang,
      child: CartePressable(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ArtisansParMetierScreen(
              slugMetier: metier.slug,
              titre: metier.nom,
            ),
          ),
        ),
        child: SizedBox(
          width: 84,
          child: Column(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: sombre
                      ? null
                      : [
                          BoxShadow(
                            color: MabokoCouleurs.principale.withValues(alpha: 0.07),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                ),
                child: VisuelMetier(metier: metier, taille: 62, tailleIcone: 27),
              ),
              const SizedBox(height: 8),
              Text(
                metier.nom,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).textTheme.bodyMedium?.color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}