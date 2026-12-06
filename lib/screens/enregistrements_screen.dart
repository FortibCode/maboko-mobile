import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/network/api_exception.dart';
import '../core/theme/maboko_theme.dart';
import '../core/widgets/etats.dart';
import '../core/widgets/visionneuse_photo.dart';
import '../features/artisans/ui/artisan_profile_screen.dart';
import '../features/fil/data/fil_repository.dart';
import '../features/fil/models/publication.dart';
import '../features/fil/ui/profil_public_screen.dart';

/// Mes enregistrements (§5.1.7).
///
/// Distinct des favoris (« Mes artisans de confiance ») : le client retrouve ici
/// les publications enregistrées depuis le fil, ainsi que ses artisans/recherches
/// mémorisés.
class EnregistrementsScreen extends StatefulWidget {
  const EnregistrementsScreen({super.key});

  @override
  State<EnregistrementsScreen> createState() => _EnregistrementsScreenState();
}

class _EnregistrementsScreenState extends State<EnregistrementsScreen>
    with SingleTickerProviderStateMixin {
  static const _fil = FilRepository();
  static const _cleArtisans = 'enregistres_artisans';
  static const _cleRecherches = 'enregistres_recherches';

  late final TabController _onglets = TabController(length: 3, vsync: this);

  List<Publication> _publications = const [];
  List<String> _artisans = const [];
  List<String> _recherches = const [];
  bool _chargement = true;
  String? _erreurPublications;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  @override
  void dispose() {
    _onglets.dispose();
    super.dispose();
  }

  Future<void> _charger() async {
    setState(() {
      _chargement = true;
      _erreurPublications = null;
    });

    final prefs = await SharedPreferences.getInstance();

    List<Publication> pubs = const [];
    String? erreurPubs;
    try {
      pubs = await _fil.publications(enregistres: true);
    } on ApiException catch (e) {
      erreurPubs = e.message;
    }

    if (!mounted) return;
    setState(() {
      _publications = pubs;
      _erreurPublications = erreurPubs;
      _artisans = prefs.getStringList(_cleArtisans) ?? [];
      _recherches = prefs.getStringList(_cleRecherches) ?? [];
      _chargement = false;
    });
  }

  Future<void> _retirerPublication(Publication pub) async {
    setState(() => _publications = _publications.where((p) => p.id != pub.id).toList());

    try {
      await _fil.basculerEnregistrement(pub.id);
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: MabokoCouleurs.danger),
      );
      await _charger();
    }
  }

  Future<void> _retirer(String cle, String element) async {
    final prefs = await SharedPreferences.getInstance();
    final liste = prefs.getStringList(cle) ?? [];
    liste.remove(element);
    await prefs.setStringList(cle, liste);

    await _charger();
  }

  Future<void> _vider(String cle, String libelle) async {
    final confirme = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Vider « $libelle » ?'),
        content: const Text('Tous les éléments de cette liste seront retirés. '
            'Cette action est irréversible.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Vider', style: TextStyle(color: MabokoCouleurs.danger)),
          ),
        ],
      ),
    );

    if (confirme != true) return;

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(cle);
    await _charger();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.fondMaboko,
      appBar: AppBar(
        title: const Text('Mes enregistrements'),
        backgroundColor: MabokoCouleurs.secondaire,
        foregroundColor: Colors.white,
        elevation: 0,
        bottom: TabBar(
          controller: _onglets,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: [
            Tab(text: 'Publications (${_publications.length})'),
            const Tab(text: 'Artisans'),
            const Tab(text: 'Recherches'),
          ],
        ),
      ),
      body: _chargement
          ? const ChargementEnCours()
          : TabBarView(
              controller: _onglets,
              children: [
                _listePublications(),
                _liste(
                  elements: _artisans,
                  cle: _cleArtisans,
                  libelle: 'artisans enregistrés',
                  icone: Icons.handyman_outlined,
                  messageVide: 'Enregistrez un artisan depuis sa fiche pour '
                      'le retrouver ici.',
                ),
                _liste(
                  elements: _recherches,
                  cle: _cleRecherches,
                  libelle: 'recherches sauvegardées',
                  icone: Icons.search_rounded,
                  messageVide: 'Sauvegardez une recherche pour la relancer en '
                      'un geste.',
                ),
              ],
            ),
    );
  }

  Widget _listePublications() {
    if (_erreurPublications != null) {
      return EtatErreur(message: _erreurPublications!, onReessayer: _charger);
    }

    if (_publications.isEmpty) {
      return RefreshIndicator(
        onRefresh: _charger,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: const [
            SizedBox(height: 60),
            EtatVide(
              icone: Icons.bookmark_border_rounded,
              titre: 'Aucune publication enregistrée',
              message: 'Appuyez sur l’icône signet sous une publication du fil pour la retrouver ici.',
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _charger,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _publications.length,
        itemBuilder: (context, i) => _cartePublication(_publications[i]),
      ),
    );
  }

  Widget _cartePublication(Publication pub) {
    final media = pub.premierMedia;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.bordureMaboko),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            onTap: () {
              if (pub.auteur.artisanId != null) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ArtisanProfileScreen(artisanId: pub.auteur.artisanId!),
                  ),
                );
              } else {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => ProfilPublicScreen(auteur: pub.auteur)),
                );
              }
            },
            leading: CircleAvatar(
              backgroundColor: MabokoCouleurs.secondaire.withValues(alpha: 0.12),
              backgroundImage: pub.auteur.avatarUrl?.isNotEmpty == true
                  ? NetworkImage(pub.auteur.avatarUrl!)
                  : null,
              child: pub.auteur.avatarUrl?.isNotEmpty == true
                  ? null
                  : const Icon(Icons.person, color: MabokoCouleurs.secondaire, size: 20),
            ),
            title: Text(
              pub.auteur.nomComplet,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5),
            ),
            subtitle: pub.auteur.metier != null
                ? Text(pub.auteur.metier!, style: TextStyle(fontSize: 12, color: context.texteSecondaireMaboko))
                : null,
            trailing: IconButton(
              icon: const Icon(Icons.bookmark_remove_outlined, color: MabokoCouleurs.secondaire),
              tooltip: 'Retirer des enregistrements',
              onPressed: () => _retirerPublication(pub),
            ),
          ),
          if (media != null)
            GestureDetector(
              onTap: () => VisionneusePhoto.ouvrir(
                context,
                urls: pub.medias,
                legende: pub.description,
              ),
              child: Image.network(
                media,
                height: 190,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  height: 120,
                  color: context.teinteMaboko,
                  child: const Center(child: Icon(Icons.broken_image_outlined)),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Text(
              pub.description,
              style: const TextStyle(fontSize: 13.5, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _liste({
    required List<String> elements,
    required String cle,
    required String libelle,
    required IconData icone,
    required String messageVide,
  }) {
    if (elements.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 60),
          EtatVide(icone: icone, titre: 'Aucun $libelle', message: messageVide),
        ],
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              Text(
                '${elements.length} élément${elements.length > 1 ? 's' : ''}',
                style: TextStyle(fontSize: 13, color: context.texteSecondaireMaboko),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: () => _vider(cle, libelle),
                icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                label: const Text('Tout vider'),
                style: TextButton.styleFrom(foregroundColor: MabokoCouleurs.danger),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            itemCount: elements.length,
            itemBuilder: (contexte, i) => _carte(elements[i], cle),
          ),
        ),
      ],
    );
  }

  Widget _carte(String element, String cle) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.bordureMaboko),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: const Icon(Icons.bookmark_rounded, color: MabokoCouleurs.secondaire, size: 20),
        title: Text(
          element,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        ),
        trailing: IconButton(
          icon: const Icon(Icons.close_rounded, size: 20),
          tooltip: 'Retirer',
          onPressed: () => _retirer(cle, element),
        ),
      ),
    );
  }
}
