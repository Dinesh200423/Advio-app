import 'package:material_ui/material_ui.dart';

import '../../domain/enums.dart';
import '../../domain/permissions.dart';

enum MenuGroup {
  money('Money'),
  workspace('Workspace'),
  you('You and ADVIO');

  const MenuGroup(this.label);
  final String label;
}

/// One place the menu can lead.
class MenuEntry {
  const MenuEntry(this.group, this.label, this.route, this.icon);
  final MenuGroup group;
  final String label;
  final String route;
  final IconData icon;
}

/// What the menu and the More page show, group by group. Each role only sees what it can open.
List<MenuEntry> menuEntriesFor(Role role) => [
  if (role.canSeeReports)
    const MenuEntry(MenuGroup.money, 'Reports', '/reports', Icons.bar_chart_rounded),
  if (role.canSeeMoney)
    const MenuEntry(MenuGroup.money, 'Expenses', '/expenses', Icons.payments_outlined),
  if (role.canSeeMoney)
    const MenuEntry(MenuGroup.money, 'Item catalogue', '/catalog', Icons.sell_outlined),
  if (role.canSeeMoney)
    const MenuEntry(
      MenuGroup.workspace,
      'Import from a file',
      '/import',
      Icons.upload_file_outlined,
    ),
  if (role.canManageTeam)
    const MenuEntry(MenuGroup.workspace, 'Team', '/team', Icons.group_outlined),
  if (role.canEditSettings)
    const MenuEntry(
      MenuGroup.workspace,
      'Business settings',
      '/settings',
      Icons.storefront_outlined,
    ),
  if (role.canManageSubscription)
    const MenuEntry(
      MenuGroup.workspace,
      'Subscription',
      '/subscription',
      Icons.workspace_premium_outlined,
    ),
  const MenuEntry(MenuGroup.you, 'My profile', '/profile', Icons.person_outline_rounded),
  const MenuEntry(MenuGroup.you, 'Terms of service', '/terms', Icons.description_outlined),
  const MenuEntry(MenuGroup.you, 'Privacy policy', '/privacy', Icons.shield_outlined),
];
