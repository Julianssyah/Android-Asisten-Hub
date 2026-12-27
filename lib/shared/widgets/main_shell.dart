import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_providers.dart';
import '../../core/routing/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/dashboard_overview_model.dart';
import '../../features/agenda/providers/agenda_providers.dart';
import '../../features/agenda/providers/notification_sync_coordinator.dart';
import '../../features/dashboard/providers/dashboard_provider.dart';

/// Main application shell hosting the 3 primary tabs:
/// Dashboard, Keuangan/Finance, and Agenda, plus consistent Settings access.
class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell>
    with WidgetsBindingObserver {
  bool _wasBackgrounded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _wasBackgrounded = true;
      unawaited(_prepareBackgroundSyncOnPause());
    } else if (state == AppLifecycleState.resumed && _wasBackgrounded) {
      _wasBackgrounded = false;
      unawaited(_syncOnResume());
    }
  }

  Future<void> _prepareBackgroundSyncOnPause() async {
    final notifications = ref.read(localNotificationServiceProvider);
    final allowed = await notifications.areNotificationsAllowedSilently();
    if (!allowed || !mounted) return;
    final scheduler = ref.read(backgroundWorkSchedulerProvider);
    await scheduler.ensurePeriodicSyncRegistered();
    final isOnline = await ref.read(connectivityServiceProvider).isOnline();
    if (!isOnline) {
      await scheduler.enqueueReconnectCatchUpSync();
    }
  }

  Future<void> _syncOnResume() async {
    final isOnline = await ref.read(connectivityServiceProvider).isOnline();
    if (!mounted || !isOnline) return;
    final dashState = ref.read(dashboardOverviewProvider);
    if (dashState.hasError) {
      ref.read(notificationSyncCoordinatorProvider).onConnectivityRestored();
      return;
    }
    final overview = dashState.value;
    if (overview != null) {
      await ref
          .read(notificationSyncCoordinatorProvider)
          .syncHeldNotificationsFromOverview(overview);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final isOnline = ref.watch(onlineStatusProvider);

    ref.listen<AsyncValue<DashboardOverviewModel>>(dashboardOverviewProvider, (
      previous,
      next,
    ) {
      if (next.isLoading || next.hasError || next.value == null) return;
      final delivered = ref
          .read(notificationSyncCoordinatorProvider)
          .consumeReconnectDeliveredCount();
      if (delivered <= 0 || !mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(strings.catchUpDeliveredBannerMsg(delivered))),
        );
    });

    return Scaffold(
      appBar: AppBar(
        title: Image.asset(
          'assets/images/logo.png',
          height: 26,
          fit: BoxFit.contain,
          semanticLabel: strings.appTitle,
        ),
        actions: <Widget>[
          IconButton(
            tooltip: strings.settingsTooltip,
            icon: const Icon(LucideIcons.settings),
            onPressed: () => context.push(AppRoutes.settings),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            if (!isOnline)
              Container(
                key: const Key('offline_status_banner'),
                width: double.infinity,
                color: AppColors.warningSurface,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                child: Row(
                  children: <Widget>[
                    const Icon(
                      LucideIcons.wifiOff,
                      size: 15,
                      color: AppColors.warning,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        strings.offlineBannerMsg,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: AppColors.warning,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(child: widget.navigationShell),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: widget.navigationShell.currentIndex,
        onDestinationSelected: (index) {
          widget.navigationShell.goBranch(
            index,
            initialLocation: index == widget.navigationShell.currentIndex,
          );
        },
        destinations: <NavigationDestination>[
          NavigationDestination(
            icon: const Icon(LucideIcons.layoutDashboard),
            selectedIcon: const Icon(LucideIcons.layoutDashboard),
            label: strings.tabDashboard,
          ),
          NavigationDestination(
            icon: const Icon(LucideIcons.wallet),
            selectedIcon: const Icon(LucideIcons.wallet),
            label: strings.tabFinance,
          ),
          NavigationDestination(
            icon: const Icon(LucideIcons.calendarDays),
            selectedIcon: const Icon(LucideIcons.calendarDays),
            label: strings.tabAgenda,
          ),
        ],
      ),
    );
  }
}
