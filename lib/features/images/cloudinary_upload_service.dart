import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

class CloudinaryImage {
  const CloudinaryImage({required this.secureUrl, required this.publicId});

  final String secureUrl;
  final String publicId;
}

class CloudinaryUploadService {
  CloudinaryUploadService({FirebaseAuth? auth, http.Client? client})
    : _auth = auth ?? FirebaseAuth.instance,
      _client = client ?? _sharedClient;

  static const _signerUrl = String.fromEnvironment(
    'CLOUDINARY_SIGNER_URL',
    defaultValue: 'https://fade-cloudinary-signer.j-abuhat-558026.workers.dev',
  );
  static final http.Client _sharedClient = http.Client();

  final FirebaseAuth _auth;
  final http.Client _client;

  Future<CloudinaryImage> upload({
    required XFile image,
    required String imageKind,
    String? barbershopId,
  }) async {
    if (_signerUrl.isEmpty) {
      throw StateError(
        'Configure CLOUDINARY_SIGNER_URL with the deployed signing Worker URL.',
      );
    }

    final user = _auth.currentUser;
    if (user == null) throw StateError('Sign in before uploading an image.');
    final idToken = await user.getIdToken();
    if (idToken == null || idToken.isEmpty) {
      throw StateError('Firebase did not provide an authentication token.');
    }

    final signResponse = await _client
        .post(
          Uri.parse(
            '${_signerUrl.replaceFirst(RegExp(r'/$'), '')}/sign-upload',
          ),
          headers: {
            'Authorization': 'Bearer $idToken',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'imageKind': imageKind,
            'barbershopId': barbershopId,
          }),
        )
        .timeout(const Duration(seconds: 20));
    final signatureData = _decodeResponse(signResponse);
    if (signResponse.statusCode != 200) {
      throw StateError(
        signatureData['error'] as String? ??
            'Cloudinary upload authorization failed.',
      );
    }

    final uploadUrl = _requiredString(signatureData, 'uploadUrl');
    final request = http.MultipartRequest('POST', Uri.parse(uploadUrl))
      ..fields.addAll({
        'api_key': _requiredString(signatureData, 'apiKey'),
        'timestamp': _requiredString(signatureData, 'timestamp'),
        'signature': _requiredString(signatureData, 'signature'),
        'folder': _requiredString(signatureData, 'folder'),
        'upload_preset': _requiredString(signatureData, 'uploadPreset'),
      })
      ..files.add(
        http.MultipartFile.fromBytes(
          'file',
          await image.readAsBytes(),
          filename: image.name,
        ),
      );

    final streamedResponse = await _client
        .send(request)
        .timeout(const Duration(minutes: 2));
    final response = await http.Response.fromStream(streamedResponse);
    final uploadData = _decodeResponse(response);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final error = uploadData['error'];
      final message = error is Map<String, dynamic>
          ? error['message'] as String?
          : null;
      throw StateError(message ?? 'Cloudinary could not upload this image.');
    }

    return CloudinaryImage(
      secureUrl: _requiredString(uploadData, 'secure_url'),
      publicId: _requiredString(uploadData, 'public_id'),
    );
  }

  Map<String, dynamic> _decodeResponse(http.Response response) {
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('The image service returned invalid data.');
    }
    return decoded;
  }

  String _requiredString(Map<String, dynamic> data, String key) {
    final value = data[key];
    if (value is! String || value.isEmpty) {
      throw FormatException('The image service response is missing $key.');
    }
    return value;
  }
}
