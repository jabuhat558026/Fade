import 'package:material_ui/material_ui.dart';

import 'auth_service.dart';

class GoogleAccountLinkSection extends StatefulWidget {
  const GoogleAccountLinkSection({super.key});

  @override
  State<GoogleAccountLinkSection> createState() =>
      _GoogleAccountLinkSectionState();
}

class _GoogleAccountLinkSectionState extends State<GoogleAccountLinkSection> {
  bool _isLinked = AuthService.instance.isGoogleLinked;
  bool _isLinking = false;

  Future<void> _linkGoogleAccount() async {
    setState(() => _isLinking = true);
    try {
      final linked = await AuthService.instance.linkGoogleAccount();
      if (!mounted) return;
      setState(() => _isLinked = linked);
      if (linked) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Google account linked.')));
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AuthService.errorMessage(error))));
    } finally {
      if (mounted) setState(() => _isLinking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OutlinedButton.icon(
          onPressed: _isLinking || _isLinked ? null : _linkGoogleAccount,
          icon: _isLinking
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(_isLinked ? Icons.verified_outlined : Icons.link_outlined),
          label: Text(
            _isLinked
                ? 'Google account linked'
                : _isLinking
                ? 'Linking Google account...'
                : 'Link Google account',
          ),
        ),
        if (!_isLinked)
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text(
              'Use the same email address as your Fade account.',
              style: TextStyle(color: Colors.black54),
            ),
          ),
      ],
    );
  }
}
