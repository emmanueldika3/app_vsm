import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../models/galleryItemsModel.dart';
import '../provider/auth_provider.dart';
import '../services/gallery_service.dart';

class GalerieScreen extends StatefulWidget {
  final String? token;
  final String? baseUrl;

  const GalerieScreen({super.key, this.token, this.baseUrl});

  @override
  State<GalerieScreen> createState() => _GalerieScreenState();
}

class _GalerieScreenState extends State<GalerieScreen> {
  // Charte couleurs VSM
  static const Color greenPrimary = Color(0xFF1E5235);
  static const Color goldAccent = Color(0xFFD4AF37);
  static const Color bordeauxRed = Color(0xFF6B1D2F);

  final ImagePicker _picker = ImagePicker();
  List<GalleryItemModel> _items = [];
  bool _isLoading = true;
  bool _isUploading = false;
  int? _downloadingId;
  String? _errorMessage;
  String _selectedCategory = 'all';

  final List _categories = [
    {'key': 'all', 'label': 'Tout'},
    {'key': 'match', 'label': 'Matchs'},
    {'key': 'training', 'label': 'Entraînements'},
    {'key': 'event', 'label': 'Événements'},
    {'key': 'general', 'label': 'Club'},
  ];

  @override
  void initState() {
    super.initState();
    _fetchGallery();
  }

  AuthProvider? _tryAuthProvider(BuildContext context) {
    try {
      return Provider.of<AuthProvider>(context, listen: false);
    } catch (_) {
      return null;
    }
  }

  GalleryService _buildService() {
    final auth = _tryAuthProvider(context);
    final resolvedToken = (widget.token != null && widget.token!.isNotEmpty)
        ? widget.token
        : auth?.token;
    final resolvedBaseUrl =
        (widget.baseUrl != null && widget.baseUrl!.isNotEmpty)
        ? widget.baseUrl
        : AuthProvider.baseUrl;

    return GalleryService(baseUrl: resolvedBaseUrl, token: resolvedToken);
  }

  bool get _canUpload {
    final auth = _tryAuthProvider(context);
    if (auth == null) return true;
    return auth.canManageGallery || auth.user == null;
  }

  bool _canDelete(GalleryItemModel item) {
    final auth = _tryAuthProvider(context);
    final user = auth?.user;
    if (user == null) return true;
    final isStaff = auth?.canDeleteGallery ?? false;
    final isAuthor = item.authorId != null && item.authorId == user.id;
    return isStaff || isAuthor;
  }

  String _categoryLabel(String key) {
    final found = _categories.firstWhere(
      (c) => c['key'] == key,
      orElse: () => {'key': key, 'label': key.toUpperCase()},
    );
    return found['label']!;
  }

  Future<void> _fetchGallery() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final service = _buildService();
      final parsed = await service.fetchGallery();

      if (!mounted) return;
      setState(() {
        _items = parsed;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Impossible de charger la galerie : $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _downloadItem(GalleryItemModel item) async {
    if (_downloadingId != null) return;

    setState(() => _downloadingId = item.id);

    try {
      final service = _buildService();
      final fileName = await service.downloadImage(item);

      if (!mounted) return;
      _showSnack('Téléchargement lancé : ${fileName ?? item.title}');
    } catch (e) {
      if (!mounted) return;
      _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
    } finally {
      if (mounted) {
        setState(() => _downloadingId = null);
      }
    }
  }

  Future<void> _openUploadModal() async {
    final titleController = TextEditingController();
    final descController = TextEditingController();
    String selectedCat = 'match';
    XFile? pickedFile;
    Uint8List? previewBytes;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (modalContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            Future<void> pickImage(ImageSource source) async {
              final file = await _picker.pickImage(
                source: source,
                imageQuality: 85,
                maxWidth: 1920,
              );
              if (file != null) {
                final bytes = await file.readAsBytes();
                setModalState(() {
                  pickedFile = file;
                  previewBytes = bytes;
                });
              }
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                MediaQuery.of(context).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Ajouter une photo à la galerie',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: greenPrimary,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(modalContext),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    GestureDetector(
                      onTap: () => pickImage(ImageSource.gallery),
                      child: Container(
                        height: 200,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: goldAccent, width: 1.2),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: previewBytes != null
                            ? Padding(
                                padding: const EdgeInsets.all(6),
                                child: Image.memory(
                                  previewBytes!,
                                  fit: BoxFit.contain,
                                  width: double.infinity,
                                  height: double.infinity,
                                ),
                              )
                            : Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: const [
                                  Icon(
                                    Icons.add_photo_alternate_outlined,
                                    size: 42,
                                    color: greenPrimary,
                                  ),
                                  SizedBox(height: 6),
                                  Text(
                                    'Appuyer pour choisir une photo',
                                    style: TextStyle(
                                      color: greenPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => pickImage(ImageSource.gallery),
                            icon: const Icon(Icons.photo_library, size: 18),
                            label: const Text('Galerie'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (!kIsWeb)
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => pickImage(ImageSource.camera),
                              icon: const Icon(Icons.camera_alt, size: 18),
                              label: const Text('Caméra'),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: titleController,
                      decoration: InputDecoration(
                        labelText: 'Titre / Légende *',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: selectedCat,
                      decoration: InputDecoration(
                        labelText: 'Catégorie',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'match', child: Text('Matchs')),
                        DropdownMenuItem(
                          value: 'training',
                          child: Text('Entraînements'),
                        ),
                        DropdownMenuItem(
                          value: 'event',
                          child: Text('Événements'),
                        ),
                        DropdownMenuItem(value: 'general', child: Text('Club')),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setModalState(() => selectedCat = val);
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: descController,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: 'Description (optionnelle)',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: greenPrimary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: _isUploading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.cloud_upload),
                      label: Text(
                        _isUploading ? 'Envoi en cours...' : 'Publier la photo',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      onPressed: _isUploading
                          ? null
                          : () async {
                              if (pickedFile == null || previewBytes == null) {
                                _showSnack(
                                  'Veuillez sélectionner une photo.',
                                  isError: true,
                                );
                                return;
                              }
                              if (titleController.text.trim().isEmpty) {
                                _showSnack(
                                  'Veuillez saisir un titre.',
                                  isError: true,
                                );
                                return;
                              }

                              Navigator.pop(modalContext);
                              await _uploadPhoto(
                                file: pickedFile!,
                                bytes: previewBytes!,
                                title: titleController.text.trim(),
                                category: selectedCat,
                                description: descController.text.trim(),
                              );
                            },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _uploadPhoto({
    required XFile file,
    required Uint8List bytes,
    required String title,
    required String category,
    required String description,
  }) async {
    setState(() => _isUploading = true);

    try {
      final service = _buildService();
      await service.uploadPhoto(
        file: file,
        bytes: bytes,
        title: title,
        category: category,
        description: description,
      );

      if (!mounted) return;
      _showSnack('Photo ajoutée à la galerie.');
      await _fetchGallery();
    } catch (e) {
      if (mounted) {
        _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  Future<void> _deleteItem(GalleryItemModel item) async {
    try {
      final service = _buildService();
      await service.deletePhoto(item.id);

      if (!mounted) return;
      setState(() {
        _items.removeWhere((e) => e.id == item.id);
      });
      _showSnack('Photo supprimée.');
    } catch (e) {
      if (mounted) {
        _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
      }
    }
  }

  void _showSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? bordeauxRed : greenPrimary,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  List<GalleryItemModel> get _filteredItems {
    if (_selectedCategory == 'all') return _items;
    return _items.where((item) => item.category == _selectedCategory).toList();
  }

  void _openPreview(GalleryItemModel item) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        final isDownloading = _downloadingId == item.id;

        return Dialog(
          backgroundColor: Colors.black,
          insetPadding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Télécharger',
                        icon: isDownloading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: goldAccent,
                                ),
                              )
                            : const Icon(
                                Icons.download_rounded,
                                color: goldAccent,
                              ),
                        onPressed: isDownloading
                            ? null
                            : () async {
                                Navigator.pop(dialogContext);
                                await _downloadItem(item);
                              },
                      ),
                      if (_canDelete(item))
                        IconButton(
                          tooltip: 'Supprimer',
                          icon: const Icon(
                            Icons.delete_outline,
                            color: Colors.redAccent,
                          ),
                          onPressed: () {
                            Navigator.pop(dialogContext);
                            _deleteItem(item);
                          },
                        ),
                    ],
                  ),
                  Expanded(
                    child: Text(
                      item.title,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.pop(dialogContext),
                  ),
                ],
              ),
              Flexible(
                child: InteractiveViewer(
                  child: Image.network(
                    item.imageUrl,
                    fit: BoxFit.contain,
                    errorBuilder: (_, error, ___) {
                      debugPrint('Aperçu galerie (${item.imageUrl}) : $error');
                      return Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.broken_image,
                              color: Colors.redAccent,
                              size: 48,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              item.imageUrl,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '$error',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
              if (item.description != null && item.description!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    item.description!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ),
              if (item.dateLabel != null && item.dateLabel!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    item.dateLabel!,
                    style: const TextStyle(color: goldAccent, fontSize: 12),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final visibleItems = _filteredItems;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Galerie VSM', style: TextStyle(color: Colors.white)),
        backgroundColor: greenPrimary,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: goldAccent),
            onPressed: _fetchGallery,
          ),
        ],
      ),
      floatingActionButton: _canUpload
          ? FloatingActionButton.extended(
              backgroundColor: greenPrimary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: goldAccent, width: 1.2),
              ),
              onPressed: _isUploading ? null : _openUploadModal,
              icon: _isUploading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: goldAccent,
                      ),
                    )
                  : const Icon(Icons.add_a_photo, color: goldAccent),
              label: Text(_isUploading ? 'Envoi...' : 'Ajouter'),
            )
          : null,
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _categories.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final cat = _categories[index];
                  final isSelected = _selectedCategory == cat['key'];
                  return ChoiceChip(
                    label: Text(cat['label']!),
                    selected: isSelected,
                    selectedColor: greenPrimary,
                    labelStyle: TextStyle(
                      color: isSelected ? Colors.white : Colors.black87,
                      fontWeight: isSelected
                          ? FontWeight.bold
                          : FontWeight.normal,
                      fontSize: 12,
                    ),
                    side: BorderSide(
                      color: isSelected ? goldAccent : Colors.grey.shade300,
                    ),
                    onSelected: (_) {
                      setState(() {
                        _selectedCategory = cat['key']!;
                      });
                    },
                  );
                },
              ),
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: greenPrimary),
                  )
                : _errorMessage != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _errorMessage!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: bordeauxRed),
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: greenPrimary,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: _fetchGallery,
                            child: const Text('Réessayer'),
                          ),
                        ],
                      ),
                    ),
                  )
                : visibleItems.isEmpty
                ? const Center(
                    child: Text('Aucune photo dans cette catégorie.'),
                  )
                : RefreshIndicator(
                    color: greenPrimary,
                    onRefresh: _fetchGallery,
                    child: GridView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 10,
                            childAspectRatio: 0.85,
                          ),
                      itemCount: visibleItems.length,
                      itemBuilder: (context, index) {
                        final item = visibleItems[index];
                        final isDownloading = _downloadingId == item.id;

                        return GestureDetector(
                          onTap: () => _openPreview(item),
                          child: Card(
                            clipBehavior: Clip.antiAlias,
                            elevation: 2,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: const BorderSide(
                                color: goldAccent,
                                width: 1,
                              ),
                            ),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Image.network(
                                  item.imageUrl,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, error, ___) {
                                    debugPrint(
                                      'Carte galerie (${item.imageUrl}) : $error',
                                    );
                                    return Container(
                                      color: Colors.grey.shade200,
                                      child: const Icon(
                                        Icons.broken_image,
                                        color: Colors.grey,
                                      ),
                                    );
                                  },
                                ),
                                Positioned(
                                  top: 8,
                                  left: 8,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: greenPrimary.withValues(
                                        alpha: 0.88,
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: goldAccent,
                                        width: 0.8,
                                      ),
                                    ),
                                    child: Text(
                                      _categoryLabel(item.category),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: 6,
                                  right: 6,
                                  child: GestureDetector(
                                    onTap: isDownloading
                                        ? null
                                        : () => _downloadItem(item),
                                    child: Container(
                                      width: 32,
                                      height: 32,
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(
                                          alpha: 0.65,
                                        ),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: goldAccent,
                                          width: 0.8,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: isDownloading
                                          ? const SizedBox(
                                              width: 15,
                                              height: 15,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: goldAccent,
                                              ),
                                            )
                                          : const Icon(
                                              Icons.download_rounded,
                                              size: 17,
                                              color: goldAccent,
                                            ),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  bottom: 0,
                                  child: Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: const BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.bottomCenter,
                                        end: Alignment.topCenter,
                                        colors: [
                                          Colors.black87,
                                          Colors.transparent,
                                        ],
                                      ),
                                    ),
                                    child: Text(
                                      item.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
