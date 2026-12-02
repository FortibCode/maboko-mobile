import 'package:flutter/material.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/maboko_theme.dart';
import '../../../core/widgets/etats.dart';
import '../../../core/widgets/visionneuse_photo.dart';
import '../../messagerie/data/messagerie_repository.dart';
import '../../messagerie/ui/conversation_screen.dart';
import '../data/fil_repository.dart';
import '../models/publication.dart';

/// Profil public d'un utilisateur (notamment un client qui a partagé des posts).
class ProfilPublicScreen extends StatefulWidget {
  const ProfilPublicScreen({
    super.key,
    required this.auteur,
    this.estMonProfil = false,
  });

  final AuteurPublication auteur;
  final bool estMonProfil;

  @override
  State<ProfilPublicScreen> createState() => _ProfilPublicScreenState();
}

class _ProfilPublicScreenState extends State<ProfilPublicScreen> {
  static const _fil = FilRepository();
  static const _messagerie = MessagerieRepository();

  List<Publication> _publications = const [];
  bool _chargement = true;
  bool _ouvertureChat = false;
  String? _erreur;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    setState(() {
      _chargement = true;
      _erreur = null;
    });

    try {
      final liste = await _fil.publications(artisanId: widget.auteur.id);
      if (!mounted) return;
      setState(() {
        _publications = liste;
        _chargement = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _erreur = e.message;
        _chargement = false;
      });
    }
  }

  Future<void> _contacter() async {
    if (_ouvertureChat || widget.auteur.id == 0) return;
    setState(() => _ouvertureChat = true);

    try {
      final conversation = await _messagerie.ouvrir(interlocuteurId: widget.auteur.id);
      if (!mounted) return;
      setState(() => _ouvertureChat = false);

      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ConversationScreen(conversation: conversation)),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _ouvertureChat = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: MabokoCouleurs.danger),
      );
    }
  }

  Future<void> _supprimer(Publication pub) async {
    final confirme = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer cette publication ?'),
        content: const Text('Elle sera retirée du fil d’actualité.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Supprimer', style: TextStyle(color: MabokoCouleurs.danger)),
          ),
        ],
      ),
    );

    if (confirme != true) return;

    try {
      await _fil.supprimerPublication(pub.id);
      await _charger();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: MabokoCouleurs.danger),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final roleLibelle = switch (widget.auteur.role) {
      'artisan' => 'Artisan Maboko',
      'chauffeur' => 'Chauffeur Maboko',
      _ => 'Membre Maboko',
    };

    return Scaffold(
      backgroundColor: context.fondMaboko,
      appBar: AppBar(
        title: Text(widget.estMonProfil ? 'Mes publications' : widget.auteur.nomComplet),
        backgroundColor: MabokoCouleurs.secondaire,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: RefreshIndicator(
        onRefresh: _charger,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: context.surfaceMaboko,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: context.bordureMaboko),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 34,
                    backgroundColor: MabokoCouleurs.secondaire.withValues(alpha: 0.12),
                    backgroundImage: widget.auteur.avatarUrl?.isNotEmpty == true
                        ? NetworkImage(widget.auteur.avatarUrl!)
                        : null,
                    child: widget.auteur.avatarUrl?.isNotEmpty == true
                        ? null
                        : const Icon(Icons.person, size: 32, color: MabokoCouleurs.secondaire),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.auteur.nomComplet,
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          roleLibelle,
                          style: const TextStyle(
                            fontSize: 13,
                            color: MabokoCouleurs.secondaire,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        // 👇 Ajout du matricule s'il existe
                        if (widget.auteur.matricule != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            widget.auteur.matricule!,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.5,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ],
                        const SizedBox(height: 4),
                        Text(
                          '${_publications.length} publication${_publications.length > 1 ? 's' : ''}',
                          style: TextStyle(fontSize: 12.5, color: context.texteSecondaireMaboko),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (!widget.estMonProfil && widget.auteur.id > 0) ...[
              const SizedBox(height: 12),
              SizedBox(
                height: 46,
                child: ElevatedButton.icon(
                  onPressed: _ouvertureChat ? null : _contacter,
                  icon: _ouvertureChat
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : const Icon(Icons.chat_bubble_outline),
                  label: const Text('Envoyer un message'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: MabokoCouleurs.secondaire,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
            const Text(
              'Publications',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            if (_chargement)
              const Padding(
                padding: EdgeInsets.only(top: 32),
                child: ChargementEnCours(),
              )
            else if (_erreur != null)
              EtatErreur(message: _erreur!, onReessayer: _charger)
            else if (_publications.isEmpty)
              const EtatVide(
                icone: Icons.photo_library_outlined,
                titre: 'Aucune publication',
                message: 'Aucune photo publiée pour le moment.',
              )
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 0.85,
                ),
                itemCount: _publications.length,
                itemBuilder: (context, i) {
                  final pub = _publications[i];
                  final media = pub.premierMedia;
                  return Container(
                    decoration: BoxDecoration(
                      color: context.surfaceMaboko,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: context.bordureMaboko),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: media == null
                                ? null
                                : () => VisionneusePhoto.ouvrir(
                                      context,
                                      urls: pub.medias,
                                      legende: pub.description,
                                    ),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                if (media != null)
                                  Image.network(
                                    media,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Container(
                                      color: context.teinteMaboko,
                                      child: const Icon(Icons.broken_image_outlined),
                                    ),
                                  )
                                else
                                  Container(color: context.teinteMaboko),
                                if (widget.estMonProfil)
                                  Positioned(
                                    top: 6,
                                    right: 6,
                                    child: GestureDetector(
                                      onTap: () => _supprimer(pub),
                                      child: Container(
                                        padding: const EdgeInsets.all(5),
                                        decoration: const BoxDecoration(
                                          color: Colors.black54,
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(Icons.delete_outline, color: Colors.white, size: 16),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(
                            pub.description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}