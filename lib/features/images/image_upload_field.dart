import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/fade_theme.dart';
import '../../widgets/fade_widgets.dart';
import 'cloudinary_upload_service.dart';

class ImageUploadField extends StatefulWidget {
  const ImageUploadField({
    super.key,
    required this.imageKind,
    required this.onUploaded,
    this.barbershopId,
    this.initialUrl = '',
    this.circularPreview = false,
  });

  final String imageKind;
  final String? barbershopId;
  final String initialUrl;
  final bool circularPreview;
  final ValueChanged<CloudinaryImage> onUploaded;

  @override
  State<ImageUploadField> createState() => _ImageUploadFieldState();
}

class _ImageUploadFieldState extends State<ImageUploadField> {
  final _picker = ImagePicker();
  String _url = '';
  Uint8List? _localImageBytes;
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    _url = widget.initialUrl;
  }

  Future<void> _selectAndUpload() async {
    try {
      final selected = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 82,
        maxWidth: 1800,
      );
      if (selected == null) return;
      final imageBytes = await selected.readAsBytes();
      if (!mounted) return;

      setState(() {
        _localImageBytes = imageBytes;
        _uploading = true;
      });
      final result = await CloudinaryUploadService().upload(
        image: selected,
        imageKind: widget.imageKind,
        barbershopId: widget.barbershopId,
      );
      if (!mounted) return;
      setState(() => _url = result.secureUrl);
      widget.onUploaded(result);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Image uploaded to Cloudinary.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Image upload failed: $error')));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final preview = widget.circularPreview
        ? Center(
            child: SizedBox.square(
              dimension: 150,
              child: ClipOval(
                child: _localImageBytes == null
                    ? FadeImage(
                        url: _url,
                        height: 150,
                        width: 150,
                        borderRadius: 0,
                      )
                    : Image.memory(
                        _localImageBytes!,
                        height: 150,
                        width: 150,
                        fit: BoxFit.cover,
                      ),
              ),
            ),
          )
        : _localImageBytes == null
        ? FadeImage(url: _url, height: 150, width: double.infinity)
        : ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.memory(
              _localImageBytes!,
              height: 150,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        preview,
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _uploading ? null : _selectAndUpload,
          icon: _uploading
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.upload_outlined),
          label: Text(
            _uploading ? 'Uploading securely...' : 'Choose and upload image',
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: FadeTheme.gold,
            side: const BorderSide(color: FadeTheme.gold),
            minimumSize: const Size.fromHeight(46),
          ),
        ),
      ],
    );
  }
}
