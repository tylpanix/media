import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/permission_service.dart';
import 'photo_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ImagePicker _picker = ImagePicker();
  final PermissionService _permissionService = PermissionService();
  List<String> _imagePaths = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadPathsList();
  }

  Future<void> _loadPathsList() async {
    final prefs = await SharedPreferences.getInstance();
    final paths = prefs.getStringList('image_paths') ?? [];
    setState(() {
      _imagePaths = paths;
    });
  }

  Future<void> _savePathsList() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('image_paths', _imagePaths);
  }

  Future<void> _pickImageFromCamera() async {
    final permission = await _permissionService.requestCameraPermission();

    if (!permission.isGranted) {
      if (permission.isPermanentlyDenied) {
        _showSettingsDialog('Камера');
      } else {
        _showDeniedSnackBar('Доступ до камери відхилено');
      }
      return;
    }

    _proceedToPickImage(ImageSource.camera, 'Фото збережено!');
  }

  Future<void> _pickImageFromGallery() async {
    final permission = await _permissionService.requestGalleryPermission();

    if (!permission.isGranted && !permission.isLimited) {
      if (permission.isPermanentlyDenied) {
        _showSettingsDialog('Галерея');
      } else {
        _showDeniedSnackBar('Доступ до галереї відхилено');
      }
      return;
    }

    _proceedToPickImage(ImageSource.gallery, 'Фото додано!');
  }

  Future<void> _proceedToPickImage(
    ImageSource source,
    String successMessage,
  ) async {
    setState(() => _isLoading = true);

    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        maxWidth: 1920,
        maxHeight: 1080,
        imageQuality: 85,
      );

      if (image != null) {
        final savedPath = await _saveImage(image);

        setState(() {
          _imagePaths.add(savedPath);
        });
        await _savePathsList();

        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(successMessage)));
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Помилка: $e')));
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<String> _saveImage(XFile image) async {
    final directory = await getApplicationDocumentsDirectory();
    final photosDir = Directory('${directory.path}/photos');

    if (!await photosDir.exists()) {
      await photosDir.create(recursive: true);
    }

    final fileName = 'photo_${DateTime.now().millisecondsSinceEpoch}.jpg';
    final filePath = '${photosDir.path}/$fileName';

    await File(image.path).copy(filePath);
    return filePath;
  }

  Future<void> _deletePhoto(int index) async {
    final imagePath = _imagePaths[index];

    try {
      final file = File(imagePath);
      if (await file.exists()) {
        await file.delete();
      }

      setState(() {
        _imagePaths.removeAt(index);
      });
      await _savePathsList();

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Фото видалено!')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Помилка видалення фото: $e')));
      }
    }
  }

  void _showSettingsDialog(String sourceName) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Дозвіл на доступ: $sourceName'),
        content: Text(
          'Доступ до функції "$sourceName" заблоковано в системі. Будь ласка, увімкніть його вручну в Налаштуваннях.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Скасувати'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _permissionService.openAppSettings();
            },
            child: const Text('Налаштування'),
          ),
        ],
      ),
    );
  }

  void _showDeniedSnackBar(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _openFullScreen(String imagePath, int index) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PhotoDetailScreen(
          imagePath: imagePath,
          index: index,
          onDelete: () => _deletePhoto(index),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.photo_library_outlined,
            size: 100,
            color: Colors.grey,
          ),
          const SizedBox(height: 16),
          Text(
            'Немає фотографій',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            'Використовуйте кнопки вгорі, щоб додати фото',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }

  Widget _buildGridView() {
    return GridView.builder(
      padding: const EdgeInsets.all(8),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
      ),
      itemCount: _imagePaths.length,
      itemBuilder: (context, index) {
        final imagePath = _imagePaths[index];
        return GestureDetector(
          onTap: () => _openFullScreen(imagePath, index),
          child: Hero(
            tag: 'photo_$index',
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.file(
                File(imagePath),
                fit: BoxFit.cover,
                cacheWidth: 300,
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('📷 My Photos'),
        actions: [
          IconButton(
            icon: const Icon(Icons.photo_library),
            onPressed: _pickImageFromGallery,
            tooltip: 'Додати з галереї',
          ),
          IconButton(
            icon: const Icon(Icons.camera_alt),
            onPressed: _pickImageFromCamera,
            tooltip: 'Зробити фото',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _imagePaths.isEmpty
          ? _buildEmptyState()
          : _buildGridView(),
    );
  }
}
