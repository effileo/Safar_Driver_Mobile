import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'core/config/app_config.dart';
import 'core/l10n/app_localizations.dart';
import 'core/network/api_client.dart';
import 'core/router/app_router.dart';
import 'core/storage/local_cache.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/screens/login_screen.dart';
import 'features/auth/screens/welcome_landing_screen.dart';
import 'features/auth/services/auth_service.dart';
import 'features/dashboard/screens/driver_home_screen.dart';
import 'features/dashboard/services/dashboard_service.dart';
import 'features/earnings/screens/checkout_summary_screen.dart';
import 'features/earnings/services/earnings_service.dart';
import 'features/profile/screens/profile_screen.dart';
import 'features/trips/models/trip_model.dart';
import 'features/trips/screens/assigned_trips_screen.dart';
import 'features/trips/screens/trip_manifest_screen.dart';
import 'features/trips/services/trip_service.dart';
import 'features/ussd/screens/ussd_simulator_screen.dart';
import 'features/ussd/services/ussd_service.dart';
import 'features/vehicle/screens/vehicle_status_screen.dart';
import 'features/vehicle/services/vehicle_service.dart';
import 'shared/widgets/language_switcher.dart';
import 'shared/widgets/offline_banner.dart';

void main() {
  runApp(const SafarDriverApp());
}

class SafarDriverApp extends StatefulWidget {
  final ApiClient? apiClient;
  final LocalCache? localCache;
  final AuthSessionResult? initialSession;
  final bool skipAutoRestore;
  final bool? forceOffline;
  final bool forceConfigError;
  final String? initialLanguage;

  const SafarDriverApp({
    super.key,
    this.apiClient,
    this.localCache,
    this.initialSession,
    this.skipAutoRestore = false,
    this.forceOffline,
    this.forceConfigError = false,
    this.initialLanguage,
  });

  @override
  State<SafarDriverApp> createState() => _SafarDriverAppState();
}

class _SafarDriverAppState extends State<SafarDriverApp> {
  late final ApiClient _apiClient;
  late final LocalCache _localCache;
  late final AuthService _authService;
  late final UssdService _ussdService;
  late final LanguageController _languageController;

  AuthSessionResult? _session;
  bool _hasConfigError = false;
  bool _isRestoring = false;
  bool _hasStarted = false;

  @override
  void initState() {
    super.initState();
    _languageController = LanguageController(
      widget.initialLanguage ??
          widget.initialSession?.driver.preferredLang ??
          AppConfig.defaultLanguage,
    );

    if (widget.forceConfigError) {
      _hasConfigError = true;
      return;
    }

    try {
      _apiClient = widget.apiClient ?? ApiClient();
    } on AppConfigException {
      _hasConfigError = true;
      return;
    }

    _localCache = widget.localCache ?? LocalCache();
    _authService = AuthService(apiClient: _apiClient, localCache: _localCache);
    _ussdService = UssdService(apiClient: _apiClient);
    _session = widget.initialSession;
    _hasStarted = _session != null;

    if (_session != null) {
      _apiClient.setToken(_session!.token);
    } else if (!widget.skipAutoRestore) {
      _restoreSession();
    }
  }

  Future<void> _restoreSession() async {
    setState(() => _isRestoring = true);
    try {
      final savedLang = await _localCache.readLanguage();
      _languageController.setLanguage(savedLang, userSelected: false);
      final restored = await _authService.restoreSession();
      if (!mounted) return;
      setState(() {
        _session = restored;
        if (restored != null) {
          _languageController.setLanguage(
            restored.driver.preferredLang,
            userSelected: false,
          );
        }
      });
    } finally {
      if (mounted) {
        setState(() => _isRestoring = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _languageController,
      builder: (context, _) {
        return MaterialApp(
          title: 'SAFAR Driver',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: _hasConfigError
              ? ConfigErrorScreen(languageController: _languageController)
              : _isRestoring
                  ? const Scaffold(
                      body: Center(child: CircularProgressIndicator()),
                    )
                  : _session == null
                      ? (!_hasStarted
                          ? WelcomeLandingScreen(
                              authService: _authService,
                              languageController: _languageController,
                              onGetStarted: () => setState(() => _hasStarted = true),
                            )
                          : LoginScreen(
                              authService: _authService,
                              languageController: _languageController,
                              onAuthenticated: (result) {
                                setState(() => _session = result);
                              },
                              onBackToLanding: () => setState(() => _hasStarted = false),
                            ))
                      : DriverShell(
                          session: _session!,
                          apiClient: _apiClient,
                          localCache: _localCache,
                          authService: _authService,
                          ussdService: _ussdService,
                          languageController: _languageController,
                          forceOffline: widget.forceOffline,
                          onSignedOut: () => setState(() {
                            _session = null;
                            _hasStarted = true;
                          }),
                        ),
        );
      },
    );
  }
}

/// Full-screen fallback shown when runtime configuration is missing or invalid.
class ConfigErrorScreen extends StatelessWidget {
  final LanguageController languageController;

  const ConfigErrorScreen({
    super.key,
    required this.languageController,
  });

  @override
  Widget build(BuildContext context) {
    final tr = languageController.tr;

    return Scaffold(
      backgroundColor: AppTheme.canvasBg,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight > 48
                      ? constraints.maxHeight - 48
                      : 0,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    LanguageSwitcher(
                      currentLang: languageController.lang,
                      onSelected: (lang) {
                        languageController.setLanguage(lang);
                      },
                    ),
                    const SizedBox(height: 24),
                    Container(
                      width: double.infinity,
                      constraints: const BoxConstraints(maxWidth: 420),
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceWhite,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppTheme.borderSlate),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: AppTheme.dangerBg,
                              shape: BoxShape.circle,
                              border: Border.all(color: AppTheme.dangerBorder),
                            ),
                            child: const Icon(
                              Icons.error_outline_rounded,
                              color: AppTheme.dangerFg,
                              size: 28,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            tr('config_error_title'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppTheme.textPrimary,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            tr('config_error_body'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppTheme.textSecondary,
                              fontSize: 14,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class DriverShell extends StatefulWidget {
  final AuthSessionResult session;
  final ApiClient apiClient;
  final LocalCache localCache;
  final AuthService authService;
  final UssdService ussdService;
  final LanguageController languageController;
  final bool? forceOffline;
  final VoidCallback onSignedOut;

  const DriverShell({
    super.key,
    required this.session,
    required this.apiClient,
    required this.localCache,
    required this.authService,
    required this.ussdService,
    required this.languageController,
    this.forceOffline,
    required this.onSignedOut,
  });

  @override
  State<DriverShell> createState() => _DriverShellState();
}

class _DriverShellState extends State<DriverShell> {
  int _tab = 0;
  bool _isOffline = false;
  final List<int> _tabRefreshSignals = <int>[0, 0, 0, 0];
  final Set<int> _dirtyTabs = <int>{};
  DateTime? _lastSyncedAt;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;

  late final DashboardService _dashboardService;
  late final TripService _tripService;
  late final EarningsService _earningsService;
  late final VehicleService _vehicleService;

  @override
  void initState() {
    super.initState();
    _isOffline = widget.forceOffline ?? widget.session.isOfflineFallback;
    _dashboardService = DashboardService(
      apiClient: widget.apiClient,
      localCache: widget.localCache,
    );
    _tripService = TripService(
      apiClient: widget.apiClient,
      localCache: widget.localCache,
    );
    _earningsService = EarningsService(
      apiClient: widget.apiClient,
      localCache: widget.localCache,
    );
    _vehicleService = VehicleService(
      apiClient: widget.apiClient,
      localCache: widget.localCache,
    );

    if (widget.forceOffline == null) {
      _initConnectivityWatcher();
    } else {
      // A forced offline start (demo / tests) still listens for platform
      // events so the offline → online resync runs when the link returns.
      _listenForConnectivityEvents();
    }
  }

  Future<void> _initConnectivityWatcher() async {
    try {
      final connectivity = Connectivity();
      final initial = await connectivity.checkConnectivity();
      if (!mounted) return;
      _applyConnectivity(initial.every((r) => r == ConnectivityResult.none));
      _listenForConnectivityEvents();
    } catch (_) {
      // Ignore platform channel absence in widget test environments.
    }
  }

  void _listenForConnectivityEvents() {
    try {
      _connectivitySub = Connectivity().onConnectivityChanged
          .listen(
        (results) {
          if (!mounted) return;
          _applyConnectivity(results.every((r) => r == ConnectivityResult.none));
        },
        onError: (Object _) {
          // No platform channel in widget tests; keep the seeded state.
        },
      );
    } catch (_) {
      // Ignore platform channel absence in widget test environments.
    }
  }

  /// Applies a connectivity state change and, on an offline → online
  /// transition, triggers the FR-17 resync (banner clear, data refresh).
  void _applyConnectivity(bool offline) {
    final wasOffline = _isOffline;
    if (wasOffline == offline) return;
    setState(() => _isOffline = offline);
    // Coming from offline and now online: resync live data.
    if (wasOffline && !offline) {
      _runReconnectSync();
    }
  }

  /// Clears the offline banner, bumps the refresh signal for the active tab,
  /// marks background tabs to refresh on next visit after caches warm, and
  /// records the sync timestamp (FR-17).
  void _runReconnectSync() {
    setState(() {
      _tabRefreshSignals[_tab]++;
      for (var i = 0; i < _tabRefreshSignals.length; i++) {
        if (i != _tab) {
          _dirtyTabs.add(i);
        }
      }
      _lastSyncedAt = DateTime.now();
    });
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(widget.languageController.tr('reconnected_snackbar')),
        behavior: SnackBarBehavior.floating,
      ),
    );
    unawaited(_warmCachesInBackground());
  }

  void _selectTab(int index) {
    setState(() {
      _tab = index;
      if (_dirtyTabs.remove(index)) {
        _tabRefreshSignals[index]++;
      }
    });
  }

  void _handleTripMutated({bool openTripsTab = false}) {
    setState(() {
      _tabRefreshSignals[0]++;
      _tabRefreshSignals[1]++;
      _tabRefreshSignals[2]++;
      if (openTripsTab) {
        _tab = 1;
        _dirtyTabs.remove(1);
      }
    });
  }

  Future<void> _warmCachesInBackground() async {
    Future<void> safely(Future<Object?> Function() task) async {
      try {
        await task();
      } catch (_) {
        // Ignore transient network/API errors during background cache warm-up.
      }
    }

    await Future.wait<void>([
      safely(() => _dashboardService.fetchDemand()),
      safely(() => _tripService.fetchDriverTrips()),
      safely(() => _earningsService.fetchSettlements()),
      safely(() => _vehicleService.fetchVehicleCompliance()),
    ]);
  }

  @override
  void dispose() {
    _connectivitySub?.cancel();
    super.dispose();
  }

  void _openTripManifest(DriverTripModel trip) {
    AppRouter.push<void>(
      context,
      TripManifestScreen(
        tripId: trip.id,
        tripService: _tripService,
        languageController: widget.languageController,
        onTripUpdated: () => _handleTripMutated(),
        onOpenUssdSimulator: _openUssdSimulator,
      ),
      routeName: AppRoutes.tripManifest,
    );
  }

  void _openUssdSimulator() {
    AppRouter.push<void>(
      context,
      UssdSimulatorScreen(
        ussdService: widget.ussdService,
        languageController: widget.languageController,
      ),
      routeName: AppRoutes.ussdSimulator,
    );
  }

  void _openProfile() {
    AppRouter.push<void>(
      context,
      ProfileScreen(
        driver: widget.session.driver,
        authService: widget.authService,
        languageController: widget.languageController,
        onSignedOut: widget.onSignedOut,
        onOpenUssdSimulator: _openUssdSimulator,
      ),
      routeName: AppRoutes.profile,
    );
  }

  @override
  Widget build(BuildContext context) {
    final tr = widget.languageController.tr;

    final pages = [
      DriverHomeScreen(
        dashboardService: _dashboardService,
        languageController: widget.languageController,
        onTripPublished: (_) => _handleTripMutated(),
        onOpenManifest: _openTripManifest,
        refreshSignal: _tabRefreshSignals[0],
      ),
      AssignedTripsScreen(
        tripService: _tripService,
        languageController: widget.languageController,
        onOpenManifest: _openTripManifest,
        refreshSignal: _tabRefreshSignals[1],
      ),
      CheckoutSummaryScreen(
        earningsService: _earningsService,
        languageController: widget.languageController,
        refreshSignal: _tabRefreshSignals[2],
      ),
      VehicleStatusScreen(
        vehicleService: _vehicleService,
        languageController: widget.languageController,
        onOpenProfile: _openProfile,
        refreshSignal: _tabRefreshSignals[3],
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppTheme.borderSlate),
        ),
        title: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: const BoxDecoration(
                color: AppTheme.accentLime,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.airport_shuttle_rounded,
                color: Colors.black,
                size: 16,
              ),
            ),
            const SizedBox(width: 9),
            Flexible(
              child: Text(
                tr('app_title'),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: LanguageSwitcher(
              currentLang: widget.languageController.lang,
              onSelected: (lang) {
                widget.languageController.setLanguage(lang);
                unawaited(widget.authService.updateLanguage(lang));
              },
            ),
          ),
          IconButton(
            key: const Key('shell_profile_btn'),
            tooltip: tr('profile_title'),
            onPressed: _openProfile,
            icon: Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppTheme.surfaceWhite,
                shape: BoxShape.circle,
                border: Border.all(color: AppTheme.accentLime.withValues(alpha: 0.7)),
              ),
              child: Text(
                widget.session.driver.initials,
                style: const TextStyle(
                  color: AppTheme.accentLime,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_isOffline)
            OfflineBanner(
              title: tr('offline_banner_title'),
              lastUpdated: _lastSyncedAt,
              onOpenUssd: _openUssdSimulator,
            ),
          Expanded(
            child: IndexedStack(
              index: _tab,
              children: pages,
            ),
          ),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppTheme.borderSlate)),
        ),
        child: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: _selectTab,
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.analytics_outlined),
              selectedIcon: const Icon(Icons.analytics_rounded),
              label: tr('tab_demand'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.directions_bus_outlined),
              selectedIcon: const Icon(Icons.directions_bus_rounded),
              label: tr('tab_trips'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.payments_outlined),
              selectedIcon: const Icon(Icons.payments_rounded),
              label: tr('tab_settle'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.verified_user_outlined),
              selectedIcon: const Icon(Icons.verified_user_rounded),
              label: tr('tab_vehicle'),
            ),
          ],
        ),
      ),
    );
  }
}
