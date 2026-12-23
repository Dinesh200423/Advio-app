import 'package:material_ui/material_ui.dart';

import '../../app/tokens.dart';
import '../../domain/enums.dart';
import '../../domain/permissions.dart';

/// One place the menu can lead. The colour is the small bar shown beside it.
class MenuEntry {
  const MenuEntry(this.label, this.route, this.color);
  final String label;
  final String route;
  final Color color;
}

/// What the menu and the More page show. Each role only sees what it can open.
List<MenuEntry> menuEntriesFor(Role role) => [
  if (role.canSeeReports) const MenuEntry('Reports', '/reports', Palette.ink),
  if (role.canSeeMoney) const MenuEntry('Expenses', '/expenses', Color(0xFFDC2626)),
  if (role.canSeeMoney) const MenuEntry('Item catalogue', '/catalog', Palette.slate),
  if (role.canSeeMoney) const MenuEntry('Import from a file', '/import', Palette.olive),
  if (role.canManageTeam) const MenuEntry('Team', '/team', Palette.ink),
  if (role.canEditSettings) const MenuEntry('Business settings', '/settings', Palette.graphite),
  if (role.canManageSubscription) const MenuEntry('Subscription', '/subscription', Palette.olive),
  const MenuEntry('My profile', '/profile', Color(0xFF16A34A)),
  const MenuEntry('Terms of service', '/terms', Palette.mute),
  const MenuEntry('Privacy policy', '/privacy', Palette.mute),
];
