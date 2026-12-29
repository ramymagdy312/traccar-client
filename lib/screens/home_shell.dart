import 'dart:ui';

import 'package:flutter/material.dart';

import '../api/dio_client.dart';
import '../l10n/app_localizations.dart';
import '../app_bootstrap.dart';
import '../auth/auth_gate.dart';
import '../auth/auth_storage.dart';
import '../auth/session_manager.dart';
import '../onboarding/product_tour.dart';
import '../onboarding/tour_step.dart';
import '../preferences.dart';
import 'services_list_screen.dart';
import 'tracking_screen.dart';
import '../settings_screen.dart';
import '../widgets/adaptive_layout.dart';
import 'package:flutter_background_geolocation/flutter_background_geolocation.dart' as bg;

/// الشاشة الرئيسية بعد تسجيل الدخول: قائمة التشغيلات كافتراضية + تنقل سفلي للتتبع والإعدادات.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _currentIndex = 0;

  static const List<_NavItemData> _tabData = [
    _NavItemData(key: 'services', icon: Icons.list_alt_rounded, activeIcon: Icons.list_alt_rounded),
    _NavItemData(key: 'tracking', icon: Icons.location_on_outlined, activeIcon: Icons.location_on_rounded),
    _NavItemData(key: 'settings', icon: Icons.settings_outlined, activeIcon: Icons.settings_rounded),
  ];

  late final ProductTour _tour = ProductTour(selectTab: _selectTab);

  @override
  void initState() {
    super.initState();
    // Has to happen before the first TourStep in the tabs is built.
    _tour.attach();
    if (ProductTour.isPending) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _startTour());
    }
  }

  @override
  void dispose() {
    _tour.detach();
    super.dispose();
  }

  /// Gives the service list a moment to load so its cards can be highlighted,
  /// and keeps the tour off screen while a dialog is in front of it.
  Future<void> _startTour() async {
    await appServicesReady;
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    await _tour.start();
  }

  Future<void> _selectTab(int index) async {
    if (!mounted || _currentIndex == index) return;
    setState(() => _currentIndex = index);
  }

  Future<void> _logout() async {
    final l = AppLocalizations.of(context)!;
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.logoutTooltip),
        content: Text(l.logoutConfirmMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l.cancelButton),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l.logoutTooltip),
          ),
        ],
      ),
    );
    if (shouldLogout != true) return;

    if (!mounted) return;
    final navigator = Navigator.of(context);
    SessionManager.cancelScheduledRefresh();
    try {
      await bg.BackgroundGeolocation.stop();
    } catch (_) {}
    await const AuthStorage().clearAll();
    await DioClient.clearCookies();
    await Preferences.instance.remove(Preferences.username);
    await Preferences.instance.remove(Preferences.roles);
    if (!mounted) return;
    await navigator.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const AuthGate()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final username = Preferences.instance.getString(Preferences.username);
    final isRepMan = _isRepMan;
    final l = AppLocalizations.of(context)!;
    final roleLabel = isRepMan ? l.roleRepMan : l.roleDriver;
    final barEdge = VerticalBarEdge.of(context);
    final viewPadding = MediaQuery.viewPaddingOf(context);
    void selectTab(int i) => setState(() => _currentIndex = i);

    final content = Scaffold(
      body: Column(
        children: [
          SafeArea(
            bottom: false,
            // Without a top status bar the header would touch the screen edge.
            minimum: const EdgeInsets.only(top: 8),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(12, 4, 8, 2),
              decoration: BoxDecoration(
                color: cs.surface,
                boxShadow: [
                  BoxShadow(
                    color: cs.shadow.withValues(alpha: 0.06),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: cs.primaryContainer.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.person_rounded,
                      color: cs.primary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          l.welcomeLabel,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                            height: 1.0,
                          ),
                        ),
                        Row(
                          children: [
                            Flexible(
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 220),
                                switchInCurve: Curves.easeOutCubic,
                                switchOutCurve: Curves.easeInCubic,
                                transitionBuilder: (child, animation) {
                                  final offsetTween = Tween<Offset>(
                                    begin: const Offset(0, 0.15),
                                    end: Offset.zero,
                                  ).animate(animation);
                                  return FadeTransition(
                                    opacity: animation,
                                    child: SlideTransition(position: offsetTween, child: child),
                                  );
                                },
                                child: Text(
                                  username != null && username.isNotEmpty ? username : '—',
                                  key: ValueKey(username ?? '—'),
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.2,
                                    height: 1.0,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            TourStep(
                              stepKey: TourKeys.role,
                              title: l.tourRoleTitle,
                              description: l.tourRoleBody,
                              targetRadius: 999,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: isRepMan
                                      ? cs.tertiaryContainer.withValues(alpha: 0.85)
                                      : cs.primaryContainer.withValues(alpha: 0.85),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  child: Text(
                                    roleLabel,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: isRepMan
                                          ? cs.onTertiaryContainer
                                          : cs.onPrimaryContainer,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.2,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: l.tourReplayLabel,
                    onPressed: _tour.start,
                    icon: const Icon(Icons.help_outline_rounded),
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(width: 40, height: 40),
                  ),
                  TourStep(
                    stepKey: TourKeys.logout,
                    title: l.tourLogoutTitle,
                    description: l.tourLogoutBody,
                    targetRadius: 999,
                    targetPadding: const EdgeInsets.all(2),
                    child: IconButton(
                      tooltip: l.logoutTooltip,
                      onPressed: _logout,
                      icon: const Icon(Icons.logout_rounded),
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(width: 40, height: 40),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: IndexedStack(
              index: _currentIndex,
              children: const [
                ServicesListScreen(),
                TrackingScreen(),
                SettingsScreen(),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar:
          barEdge != null
              ? null
              : _PremiumNavBar(
                currentIndex: _currentIndex,
                onTap: selectTab,
                items: _tabData,
              ),
    );

    Widget verticalBar(double width) => SizedBox(
      key: const ValueKey('vertical-bar'),
      width: width,
      child: _PremiumNavBar(
        axis: Axis.vertical,
        currentIndex: _currentIndex,
        onTap: selectTab,
        items: _tabData,
      ),
    );

    // The tree keeps the same shape with and without the vertical bar, so
    // folding or rotating never recreates the tabs and loses their state.
    // The outer widget is a Material rather than a Scaffold so snack bars
    // attach to [content] and do not cover the vertical tabs.
    final shell = Material(
      color: cs.surface,
      child: Row(
        // The bar edge is physical, so it must not flip in Arabic.
        textDirection: TextDirection.ltr,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (barEdge == VerticalBarEdge.left) verticalBar(viewPadding.left),
          Expanded(
            key: const ValueKey('content'),
            child: MediaQuery.removePadding(
              context: context,
              removeLeft: barEdge == VerticalBarEdge.left,
              removeRight: barEdge == VerticalBarEdge.right,
              child: content,
            ),
          ),
          if (barEdge == VerticalBarEdge.right) verticalBar(viewPadding.right),
        ],
      ),
    );
    return TourScope(tour: _tour, child: shell);
  }

  bool get _isRepMan {
    final raw = Preferences.instance.getString(Preferences.roles) ?? '';
    if (raw.isEmpty) return false;
    return raw
        .split(',')
        .map((e) => e.trim().toLowerCase())
        .contains('repman');
  }
}

class _NavItemData {
  final String key;
  final IconData icon;
  final IconData activeIcon;
  const _NavItemData({required this.key, required this.icon, required this.activeIcon});
}

class _PremiumNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<_NavItemData> items;

  /// Horizontal at the bottom, or vertical inside the iPhone Duo status bar.
  final Axis axis;

  /// Kept free at both ends of the vertical bar: depending on rotation the
  /// camera sits at either end, and the safe area is identical in both cases.
  static const double _cameraExtent = 84;

  const _PremiumNavBar({
    required this.currentIndex,
    required this.onTap,
    required this.items,
    this.axis = Axis.horizontal,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final l = AppLocalizations.of(context)!;
    final labels = [l.servicesTabLabel, l.trackingTabLabel, l.settingsTabLabel];
    final tourSteps = [
      (key: TourKeys.tabServices, title: l.tourTabServicesTitle, body: l.tourTabServicesBody),
      (key: TourKeys.tabTracking, title: l.tourTabTrackingTitle, body: l.tourTabTrackingBody),
      (key: TourKeys.tabSettings, title: l.tourTabSettingsTitle, body: l.tourTabSettingsBody),
    ];
    final bottomPadding = MediaQuery.of(context).viewPadding.bottom;

    Widget tab(int i, {EdgeInsets targetPadding = EdgeInsets.zero}) => TourStep(
      stepKey: tourSteps[i].key,
      title: tourSteps[i].title,
      description: tourSteps[i].body,
      targetPadding: targetPadding,
      child: _NavItem(
        icon: items[i].icon,
        activeIcon: items[i].activeIcon,
        label: labels[i],
        selected: i == currentIndex,
        onTap: () => onTap(i),
      ),
    );

    if (axis == Axis.vertical) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: _cameraExtent),
        child: Align(
          alignment: Alignment.bottomCenter,
          // Scrolls only if large text makes the tabs taller than the bar.
          child: SingleChildScrollView(
            reverse: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (var i = 0; i < items.length; i++) tab(i)],
            ),
          ),
        ),
      );
    }

    return ClipRRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          decoration: BoxDecoration(
            color: (isDark ? cs.surface : cs.surfaceContainerLowest)
                .withValues(alpha: isDark ? 0.85 : 0.92),
            border: Border(
              top: BorderSide(
                color: cs.outlineVariant.withValues(alpha: isDark ? 0.2 : 0.15),
              ),
            ),
            boxShadow: [
              BoxShadow(
                color: cs.shadow.withValues(alpha: isDark ? 0.25 : 0.08),
                blurRadius: 24,
                offset: const Offset(0, -6),
              ),
            ],
          ),
          padding: EdgeInsets.only(bottom: bottomPadding, top: 6),
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: tab(
                    i,
                    targetPadding: const EdgeInsets.symmetric(vertical: 2),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final iconColor = selected ? cs.primary : cs.onSurfaceVariant.withValues(alpha: 0.6);
    final labelColor = selected ? cs.primary : cs.onSurfaceVariant.withValues(alpha: 0.55);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              padding: EdgeInsets.symmetric(
                horizontal: selected ? 20 : 12,
                vertical: selected ? 8 : 6,
              ),
              decoration: BoxDecoration(
                color: selected
                    ? cs.primary.withValues(alpha: isDark ? 0.15 : 0.1)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
              ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                switchInCurve: Curves.easeOutCubic,
                transitionBuilder: (child, animation) => ScaleTransition(
                  scale: Tween<double>(begin: 0.8, end: 1.0).animate(animation),
                  child: FadeTransition(opacity: animation, child: child),
                ),
                child: Icon(
                  selected ? activeIcon : icon,
                  key: ValueKey(selected),
                  size: selected ? 26 : 24,
                  color: iconColor,
                ),
              ),
            ),
            const SizedBox(height: 3),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 250),
              style: theme.textTheme.labelSmall!.copyWith(
                color: labelColor,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                fontSize: selected ? 12 : 11,
                letterSpacing: selected ? 0.3 : 0,
              ),
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      ),
    );
  }
}
