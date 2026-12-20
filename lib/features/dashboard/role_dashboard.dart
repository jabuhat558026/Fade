import 'package:material_ui/material_ui.dart';

import '../../models/app_user.dart';
import '../customer/customer_workspace.dart';
import '../management/management_workspace.dart';

class RoleDashboard extends StatelessWidget {
  const RoleDashboard({super.key, required this.profile});

  final AppUser profile;

  @override
  Widget build(BuildContext context) {
    switch (profile.role) {
      case AppRole.customer:
        return CustomerWorkspace(profile: profile);
      case AppRole.manager:
        return ManagerWorkspace(profile: profile);
      case AppRole.admin:
        return AdminWorkspace(profile: profile);
      case AppRole.unknown:
        return const Scaffold(
          body: Center(
            child: Text('This Fade account does not have a supported role.'),
          ),
        );
    }
  }
}
