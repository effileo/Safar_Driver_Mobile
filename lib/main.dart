import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/config/app_config.dart';
import 'core/l10n/app_localizations.dart';
import 'core/l10n/oromo_material_localizations.dart';
import 'core/network/api_client.dart';
import 'core/network/live_updates.dart';
import 'core/router/app_router.dart';
import 'core/storage/local_cache.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/ethiopian_time.dart';
import 'features/alerts/models/driver_alert.dart';
import 'features/alerts/screens/alerts_screen.dart';
import 'features/alerts/services/alerts_controller.dart';
import 'features/alerts/services/alerts_service.dart';
import 'features/auth/screens/login_screen.dart';
import 'features/auth/screens/welcome_landing_screen.dart';
import 'features/auth/services/auth_service.dart';
import 'features/dashboard/screens/driver_home_screen.dart';
import 'features/dashboard/services/dashboard_service.dart';
import 'features/earnings/screens/checkout_summary_screen.dart';
import 'features/earnings/screens/earnings_screen.dart';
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
import 'shared/widgets/highland.dart';
import 'shared/widgets/language_switcher.dart';
import 'shared/widgets/offline_banner.dart';
import 'shared/widgets/safar_brand.dart';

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
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  late final ApiClient _apiClient;
  late final LocalCache _localCache;
  late final AuthService _authService;
  late final UssdService _ussdService;
  late final LanguageController _languageController;

  void Function()? _previousOnUnauthorized;
  bool _apiClientInitialized = false;
  bool _handlingUnauthorized = false;

  AuthSessionResult? _session;
  bool _hasConfigError = false;
  bool _isRestoring = false;
  bool _hasStarted = false;
  String? _sessionExpiredMessage;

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

    _apiClientInitialized = true;
    _previousOnUnauthorized = _apiClient.onUnauthorized;
    _apiClient.onUnauthorized = _handleUnauthorized;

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

  @override
  void dispose() {
    if (_apiClientInitialized) {
      _apiClient.onUnauthorized = _previousOnUnauthorized;
    }
    super.dispose();
  }

  Future<void> _handleUnauthorized() async {
    if (_handlingUnauthorized) return;
    if (_session == null && !_isRestoring) return;
    _handlingUnauthorized = true;
    _previousOnUnauthorized?.call();

    try {
      await _authService.signOut();
      if (!mounted) return;
      _navigatorKey.currentState?.popUntil((route) => route.isFirst);
      setState(() {
        _session = null;
        _isRestoring = false;
        _hasStarted = true;
        _sessionExpiredMessage = _languageController.tr('session_expired_message');
      });
    } finally {
      _handlingUnauthorized = false;
    }
  }

  Future<void> _restoreSession() async {
    setState(() => _isRestoring = true);
    try {
      final pendingLang = await _localCache.readPendingLanguage();
      final savedLang = await _localCache.readLanguage();
      if (!mounted) return;
      _languageController.setLanguage(
        pendingLang ?? savedLang,
        userSelected: false,
      );
      final restored = await _authService.restoreSession();
      if (!mounted) return;
      if (restored != null) {
        final stillPending = await _localCache.readPendingLanguage();
        setState(() {
          _session = restored;
          _sessionExpiredMessage = null;
          _languageController.setLanguage(
            stillPending ?? restored.driver.preferredLang,
            userSelected: false,
          );
        });
      }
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
          navigatorKey: _navigatorKey,
          title: 'Safar Driver',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          locale: AppLocalizations.localeFor(_languageController.lang),
          supportedLocales: const <Locale>[
            Locale('en'),
            Locale('am'),
            Locale('om'),
          ],
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            OromoMaterialLocalizationsDelegate(),
            OromoWidgetsLocalizationsDelegate(),
            OromoCupertinoLocalizationsDelegate(),
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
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
                              noticeMessage: _sessionExpiredMessage,
                              onAuthenticated: (result) {
                                setState(() {
                                  _session = result;
                                  _sessionExpiredMessage = null;
                                });
                              },
                              onBackToLanding: () => setState(() {
                                _hasStarted = false;
                                _sessionExpiredMessage = null;
                              }),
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
                            _sessionExpiredMessage = null;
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

class _DriverShellState extends State<DriverShell> with WidgetsBindingObserver {
  int _tab = 0;
  bool _isOffline = false;
  late final ValueNotifier<bool> _isOfflineNotifier;
  bool _isServerUnreachable = false;
  late final ValueNotifier<bool> _isServerUnreachableNotifier;
  void Function(bool isReachable)? _previousOnServerReachabilityChanged;
  final List<int> _tabRefreshSignals = <int>[0, 0, 0, 0];
  final Set<int> _dirtyTabs = <int>{};
  final ValueNotifier<int> _liveTick = ValueNotifier<int>(0);
  final ValueNotifier<int> _announceSignal = ValueNotifier<int>(0);
  final ValueNotifier<DemandFocus?> _demandFocus =
      ValueNotifier<DemandFocus?>(null);
  DateTime? _lastSyncedAt;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  Timer? _alertsTimer;
  bool _isInForeground = true;
  List<DriverTripModel> _knownTrips = const <DriverTripModel>[];

  late final DashboardService _dashboardService;
  late final TripService _tripService;
  late final EarningsService _earningsService;
  late final VehicleService _vehicleService;
  late final AlertsService _alertsService;
  late final AlertsController _alertsController;
  late final LiveUpdates _liveUpdates;

  @override
  void initState() {
    super.initState();
    _isOffline = widget.forceOffline ?? widget.session.isOfflineFallback;
    _isOfflineNotifier = ValueNotifier<bool>(_isOffline);
    _isServerUnreachableNotifier = ValueNotifier<bool>(false);
    _previousOnServerReachabilityChanged =
        widget.apiClient.onServerReachabilityChanged;
    widget.apiClient.onServerReachabilityChanged =
        _handleServerReachabilityChanged;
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
    _alertsService = AlertsService(
      apiClient: widget.apiClient,
      localCache: widget.localCache,
    );
    _alertsController = AlertsController(alertsService: _alertsService);
    _liveUpdates = LiveUpdates(
      apiClient: widget.apiClient,
      onChange: _handleLiveChange,
    );

    WidgetsBinding.instance.addObserver(this);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _isInForeground =
        lifecycle == null || lifecycle == AppLifecycleState.resumed;
    unawaited(_alertsController.refresh());
    if (_isInForeground) {
      _startForegroundRefreshTimer();
    }
    if (!_isOffline &&
        (_isInForeground || lifecycle == AppLifecycleState.inactive)) {
      _liveUpdates.start();
    }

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

  /// Tracks whether the backend server is reachable independently of device
  /// connectivity. When unreachable, pages showing earlier live data display
  /// their saved-data notice; once reachable again, other tabs are marked to
  /// refresh when opened.
  void _handleServerReachabilityChanged(bool isReachable) {
    _previousOnServerReachabilityChanged?.call(isReachable);
    if (!mounted) return;
    if (!isReachable) {
      if (_isServerUnreachable) return;
      _isServerUnreachable = true;
      _isServerUnreachableNotifier.value = true;
      return;
    }
    if (!_isServerUnreachable) return;
    _isServerUnreachable = false;
    _isServerUnreachableNotifier.value = false;
    if (_isInForeground && !_isOffline) _liveUpdates.start();
    unawaited(_alertsController.refresh());
    _tickLiveRefresh();
  }

  /// Applies a connectivity state change and, on an offline → online
  /// transition, triggers the FR-17 resync (banner clear, data refresh).
  void _applyConnectivity(bool offline) {
    final wasOffline = _isOffline;
    if (wasOffline == offline) return;
    _isOfflineNotifier.value = offline;
    setState(() => _isOffline = offline);
    if (offline) {
      _liveUpdates.stop();
    } else if (_isInForeground) {
      _liveUpdates.start();
    }
    // Coming from offline and now online: resync live data.
    if (wasOffline && !offline) {
      _runReconnectSync();
    }
  }

  /// Clears the offline banner, bumps the refresh signal for the active tab,
  /// marks background tabs to refresh on next visit, and refreshes caches.
  /// `_lastSyncedAt` is updated only after at least one live refresh succeeds.
  void _runReconnectSync() {
    setState(() {
      _tabRefreshSignals[_tab]++;
      for (var i = 0; i < _tabRefreshSignals.length; i++) {
        if (i != _tab) {
          _dirtyTabs.add(i);
        }
      }
    });
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(widget.languageController.tr('reconnected_snackbar')),
        behavior: SnackBarBehavior.floating,
      ),
    );
    unawaited(_alertsController.refresh());
    unawaited(_warmCachesInBackground());
  }

  void _tickLiveRefresh() {
    if (!mounted || _isOffline || _isServerUnreachable) return;
    _liveTick.value++;
    for (var i = 0; i < _tabRefreshSignals.length; i++) {
      if (i != _tab) {
        _dirtyTabs.add(i);
      }
    }
  }

  void _handleLiveChange() {
    if (!mounted || _isOffline) return;
    unawaited(_alertsController.refresh(afterCurrent: true));
    _tickLiveRefresh();
  }

  void _startForegroundRefreshTimer() {
    _alertsTimer?.cancel();
    _alertsTimer = Timer.periodic(
      const Duration(seconds: 60),
      (_) {
        if (!mounted || !_isInForeground || _isOffline) return;
        unawaited(_alertsController.refresh());
        _tickLiveRefresh();
      },
    );
  }

  void _stopForegroundRefreshTimer() {
    _alertsTimer?.cancel();
    _alertsTimer = null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final cameFromBackground = !_isInForeground;
      _isInForeground = true;
      _startForegroundRefreshTimer();
      if (!_isOffline) _liveUpdates.start();
      if (cameFromBackground && !_isOffline) {
        unawaited(_alertsController.refresh());
        _tickLiveRefresh();
      }
    } else {
      _isInForeground = false;
      _stopForegroundRefreshTimer();
      // An inactive window is still visible, such as beside another window.
      if (state != AppLifecycleState.inactive) _liveUpdates.stop();
    }
  }

  String _todayApiDate() {
    final now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
  }

  Future<void> _persistLanguage(String lang) => persistLanguageWithFeedback(
        context: context,
        authService: widget.authService,
        languageController: widget.languageController,
        lang: lang,
      );

  void _selectTab(int index) {
    setState(() {
      _tab = index;
      if (_dirtyTabs.remove(index)) {
        _tabRefreshSignals[index]++;
      }
    });
  }

  void _openAnnounceFromNav() {
    _selectTab(0);
    _announceSignal.value++;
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

  void _saveManifestsForOffline(List<DriverTripModel> trips) {
    if (!mounted || _isOffline || _isServerUnreachable) return;
    unawaited(
      _tripService.saveManifestsForOffline(trips).catchError((Object _) {
        // Only a copy for later; opening a trip loads it again anyway.
      }),
    );
  }

  Future<void> _warmCachesInBackground() async {
    var anyLiveSuccess = false;
    Future<void> safely(Future<bool> Function() task) async {
      try {
        if (await task()) {
          anyLiveSuccess = true;
        }
      } catch (_) {
        // Ignore transient network/API errors during background cache warm-up.
      }
    }

    await Future.wait<void>([
      safely(() async {
        final demand = await _dashboardService.fetchDemand(date: _todayApiDate());
        return !demand.isFromCache;
      }),
      safely(() async {
        final trips = await _tripService.fetchDriverTrips();
        if (!trips.isFromCache) _saveManifestsForOffline(trips.trips);
        return !trips.isFromCache;
      }),
      safely(() async {
        final settlements = await _earningsService.fetchSettlements();
        return !settlements.isFromCache;
      }),
      safely(() async {
        final vehicle = await _vehicleService.fetchVehicleCompliance();
        return !vehicle.isFromCache;
      }),
      safely(() async {
        await widget.authService.syncPendingLanguage();
        return false;
      }),
    ]);

    if (anyLiveSuccess && mounted) {
      setState(() => _lastSyncedAt = DateTime.now());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopForegroundRefreshTimer();
    _liveUpdates.stop();
    _alertsController.dispose();
    widget.apiClient.onServerReachabilityChanged =
        _previousOnServerReachabilityChanged;
    _connectivitySub?.cancel();
    _liveTick.dispose();
    _announceSignal.dispose();
    _demandFocus.dispose();
    _isOfflineNotifier.dispose();
    _isServerUnreachableNotifier.dispose();
    super.dispose();
  }

  void _openAlerts() {
    AppRouter.push<void>(
      context,
      AlertsScreen(
        controller: _alertsController,
        languageController: widget.languageController,
        isOffline: _isOffline,
        isOfflineListenable: _isOfflineNotifier,
        isServerUnreachableListenable: _isServerUnreachableNotifier,
        onTapAlert: (alert) => unawaited(_handleAlertTap(alert)),
      ),
      routeName: AppRoutes.alerts,
    );
  }

  Future<void> _handleAlertTap(DriverAlert alert) async {
    switch (alert.type) {
      case DriverAlertType.settlementPaid:
        _selectTab(2);
        return;
      case DriverAlertType.demandHigh:
        _openDemand(alert, DateTime.tryParse(alert.date ?? ''));
        return;
      case DriverAlertType.queueRejected:
        final departure = alert.plannedDeparture;
        _openDemand(
          alert,
          departure == null ? null : EthiopianTime.toEthiopianWall(departure),
        );
        return;
      case DriverAlertType.queueApproved:
      case DriverAlertType.tripApproved:
      case DriverAlertType.tripRejected:
        final tripId = alert.tripId;
        if (tripId == null || tripId.isEmpty) {
          _selectTab(1);
          return;
        }
        var match = _findTripById(_knownTrips, tripId);
        if (match == null) {
          try {
            final fresh = await _tripService.fetchDriverTrips();
            if (!mounted) return;
            _knownTrips = fresh.trips;
            match = _findTripById(fresh.trips, tripId);
          } catch (_) {
            // Fall back to the Trips tab if trips cannot be fetched.
          }
        }
        if (!mounted) return;
        if (match != null) {
          _openTripManifest(match);
        } else {
          _selectTab(1);
        }
        return;
    }
  }

  void _openDemand(DriverAlert alert, DateTime? day) {
    // A pending refresh would only load the old day again.
    _dirtyTabs.remove(0);
    _selectTab(0);
    if (day == null) return;
    _demandFocus.value = DemandFocus(
      day: DateTime(day.year, day.month, day.day),
      origin: alert.origin,
      destination: alert.destination,
    );
  }

  DriverTripModel? _findTripById(List<DriverTripModel> trips, String tripId) {
    for (final trip in trips) {
      if (trip.id == tripId) return trip;
    }
    return null;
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
        isOffline: _isOffline,
        isOfflineListenable: _isOfflineNotifier,
        isServerUnreachableListenable: _isServerUnreachableNotifier,
        liveTick: _liveTick,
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

  void _openEarnings() {
    AppRouter.push<void>(
      context,
      EarningsScreen(
        earningsService: _earningsService,
        languageController: widget.languageController,
      ),
      routeName: AppRoutes.earnings,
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
        onOpenEarnings: _openEarnings,
      ),
      routeName: AppRoutes.profile,
    );
  }

  @override
  Widget build(BuildContext context) {
    final tr = widget.languageController.tr;
    final bottomSafe = MediaQuery.paddingOf(context).bottom;
    final tabTime = switch (_tab) {
      0 => DayTime.dawn,
      1 => DayTime.night,
      2 => DayTime.dusk,
      _ => DayTime.noon,
    };

    final pages = [
      DriverHomeScreen(
        dashboardService: _dashboardService,
        languageController: widget.languageController,
        onTripPublished: (_) => _handleTripMutated(),
        onOpenManifest: _openTripManifest,
        refreshSignal: _tabRefreshSignals[0],
        announceSignal: _announceSignal,
        focusListenable: _demandFocus,
        isOffline: _isOffline,
        isOfflineListenable: _isOfflineNotifier,
        isServerUnreachableListenable: _isServerUnreachableNotifier,
        liveTick: _liveTick,
        isActiveTab: _tab == 0,
      ),
      AssignedTripsScreen(
        tripService: _tripService,
        languageController: widget.languageController,
        onOpenManifest: _openTripManifest,
        onTripsLoaded: (trips) {
          _knownTrips = trips;
          _saveManifestsForOffline(trips);
        },
        refreshSignal: _tabRefreshSignals[1],
        isOffline: _isOffline,
        isOfflineListenable: _isOfflineNotifier,
        isServerUnreachableListenable: _isServerUnreachableNotifier,
        liveTick: _liveTick,
        isActiveTab: _tab == 1,
      ),
      CheckoutSummaryScreen(
        earningsService: _earningsService,
        languageController: widget.languageController,
        onOpenEarnings: _openEarnings,
        refreshSignal: _tabRefreshSignals[2],
        isOffline: _isOffline,
        isOfflineListenable: _isOfflineNotifier,
        isServerUnreachableListenable: _isServerUnreachableNotifier,
        liveTick: _liveTick,
        isActiveTab: _tab == 2,
      ),
      VehicleStatusScreen(
        vehicleService: _vehicleService,
        languageController: widget.languageController,
        onOpenProfile: _openProfile,
        refreshSignal: _tabRefreshSignals[3],
        isOffline: _isOffline,
        isOfflineListenable: _isOfflineNotifier,
        isServerUnreachableListenable: _isServerUnreachableNotifier,
        liveTick: _liveTick,
        isActiveTab: _tab == 3,
      ),
    ];

    final navItems = <({IconData icon, IconData selectedIcon, String label})>[
      (
        icon: Icons.analytics_outlined,
        selectedIcon: Icons.analytics_rounded,
        label: tr('tab_demand'),
      ),
      (
        icon: Icons.directions_bus_outlined,
        selectedIcon: Icons.directions_bus_rounded,
        label: tr('tab_trips'),
      ),
      (
        icon: Icons.payments_outlined,
        selectedIcon: Icons.payments_rounded,
        label: tr('tab_settle'),
      ),
      (
        icon: Icons.verified_user_outlined,
        selectedIcon: Icons.verified_user_rounded,
        label: tr('tab_vehicle'),
      ),
    ];

    return Scaffold(
      extendBody: true,
      appBar: HighlandAppBar(
        time: tabTime,
        title: Align(
          alignment: AlignmentDirectional.centerStart,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: SafarLogo(
              lang: widget.languageController.lang,
              semanticLabel: tr('app_title'),
              height: 30,
              color: Colors.white,
            ),
          ),
        ),
        actions: [
          Center(
            child: LanguageSwitcher(
              currentLang: widget.languageController.lang,
              trackColor: Colors.white.withValues(alpha: 0.16),
              borderColor: Colors.transparent,
              selectedBgColor: Colors.white,
              selectedTextColor: AppTheme.brandTeal,
              unselectedTextColor: Colors.white,
              onSelected: (lang) {
                widget.languageController.setLanguage(lang);
                unawaited(_persistLanguage(lang));
              },
            ),
          ),
          Center(
            child: _UssdButton(
              tooltip: tr('launch_ussd_btn'),
              onPressed: _openUssdSimulator,
            ),
          ),
          Center(
            child: _AlertsBellButton(
              controller: _alertsController,
              tooltip: tr('alerts_title'),
              badgeBorderColor: tabTime.topColor,
              onPressed: _openAlerts,
            ),
          ),
          IconButton(
            key: const Key('shell_profile_btn'),
            tooltip: tr('profile_title'),
            onPressed: _openProfile,
            icon: Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1.5),
              ),
              child: Text(
                widget.session.driver.initials,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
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
              languageController: widget.languageController,
            ),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeBottom: true,
              child: Padding(
                padding: EdgeInsets.only(bottom: 76 + bottomSafe),
                child: IndexedStack(
                  index: _tab,
                  children: pages,
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _HighlandBottomNav(
        bottomSafe: bottomSafe,
        selectedTab: _tab,
        items: navItems,
        announceLabel: tr('announce_short'),
        announceSemanticLabel: tr('announce_trip_btn'),
        onSelectTab: _selectTab,
        onAnnounceTap: _openAnnounceFromNav,
      ),
    );
  }
}

/// Opens the *842# phone simulator, which stands in for a real USSD line.
class _UssdButton extends StatelessWidget {
  final String tooltip;
  final VoidCallback onPressed;

  const _UssdButton({required this.tooltip, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        label: tooltip,
        excludeSemantics: true,
        onTap: onPressed,
        child: InkWell(
          key: const Key('shell_ussd_btn'),
          borderRadius: BorderRadius.circular(22),
          onTap: onPressed,
          child: SizedBox(
            width: 58,
            height: 44,
            child: Center(
              child: Container(
                width: 50,
                height: 28,
                padding: const EdgeInsets.symmetric(horizontal: 5),
                decoration: BoxDecoration(
                  color: AppTheme.accentAmber,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    AppConfig.ussdMainCode,
                    style: TextStyle(
                      color: AppTheme.heroDarkTeal,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AlertsBellButton extends StatelessWidget {
  final AlertsController controller;
  final String tooltip;
  final Color badgeBorderColor;
  final VoidCallback onPressed;

  const _AlertsBellButton({
    required this.controller,
    required this.tooltip,
    required this.badgeBorderColor,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final count = controller.unreadCount;
        final badgeText = count > 9 ? '9+' : '$count';
        return IconButton(
          key: const Key('alerts_bell'),
          tooltip: tooltip,
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          padding: const EdgeInsets.all(6),
          onPressed: onPressed,
          icon: Semantics(
            label: tooltip,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(
                  Icons.notifications_outlined,
                  color: Colors.white,
                  size: 24,
                ),
                if (count > 0)
                  Positioned(
                    right: -6,
                    top: -5,
                    child: ExcludeSemantics(
                      child: Container(
                        key: const Key('alerts_badge'),
                        constraints: const BoxConstraints(
                          minWidth: 18,
                          minHeight: 18,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 1,
                        ),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppTheme.coral,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: badgeBorderColor,
                            width: 1.5,
                          ),
                        ),
                        child: Text(
                          badgeText,
                          textScaler: TextScaler.noScaling,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            height: 1.1,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _HighlandBottomNav extends StatelessWidget {
  static const double _overlap = 22;
  static const double _barHeight = 76;

  final double bottomSafe;
  final int selectedTab;
  final List<({IconData icon, IconData selectedIcon, String label})> items;
  final String announceLabel;
  final String announceSemanticLabel;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onAnnounceTap;

  const _HighlandBottomNav({
    required this.bottomSafe,
    required this.selectedTab,
    required this.items,
    required this.announceLabel,
    required this.announceSemanticLabel,
    required this.onSelectTab,
    required this.onAnnounceTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: _overlap + _barHeight + bottomSafe,
      width: double.infinity,
      child: Stack(
        children: [
          const Positioned.fill(
            child: CustomPaint(
              painter: _NavBarPainter(overlap: _overlap),
            ),
          ),
          Positioned.fill(
            bottom: bottomSafe,
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Material(
                  type: MaterialType.transparency,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: _overlap),
                          child: _ShellNavItem(
                            icon: items[0].icon,
                            selectedIcon: items[0].selectedIcon,
                            label: items[0].label,
                            selected: selectedTab == 0,
                            onTap: () => onSelectTab(0),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: _overlap),
                          child: _ShellNavItem(
                            icon: items[1].icon,
                            selectedIcon: items[1].selectedIcon,
                            label: items[1].label,
                            selected: selectedTab == 1,
                            onTap: () => onSelectTab(1),
                          ),
                        ),
                      ),
                      Expanded(
                        child: _NavAnnounceButton(
                          key: const Key('nav_announce_btn'),
                          label: announceLabel,
                          semanticLabel: announceSemanticLabel,
                          onTap: onAnnounceTap,
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: _overlap),
                          child: _ShellNavItem(
                            icon: items[2].icon,
                            selectedIcon: items[2].selectedIcon,
                            label: items[2].label,
                            selected: selectedTab == 2,
                            onTap: () => onSelectTab(2),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: _overlap),
                          child: _ShellNavItem(
                            icon: items[3].icon,
                            selectedIcon: items[3].selectedIcon,
                            label: items[3].label,
                            selected: selectedTab == 3,
                            onTap: () => onSelectTab(3),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavBarPainter extends CustomPainter {
  final double overlap;

  const _NavBarPainter({required this.overlap});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final top = overlap;
    final dipY = top + 48;

    final path = Path()
      ..moveTo(0, top)
      ..lineTo(cx - 54, top)
      ..cubicTo(cx - 36, top, cx - 38, dipY, cx, dipY)
      ..cubicTo(cx + 38, dipY, cx + 36, top, cx + 54, top)
      ..lineTo(w, top)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();

    canvas.drawPath(path, Paint()..color = AppTheme.heroDarkTeal);
  }

  @override
  bool shouldRepaint(covariant _NavBarPainter oldDelegate) =>
      overlap != oldDelegate.overlap;
}

class _NavAnnounceButton extends StatelessWidget {
  final String label;
  final String semanticLabel;
  final VoidCallback onTap;

  const _NavAnnounceButton({
    super.key,
    required this.label,
    required this.semanticLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Column(
          children: [
            Container(
              width: 62,
              height: 62,
              decoration: const BoxDecoration(
                color: AppTheme.accentAmber,
                shape: BoxShape.circle,
              ),
              child: const Center(
                child: SizedBox(
                  width: 26,
                  height: 26,
                  child: CustomPaint(painter: _PlusPainter()),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10, left: 2, right: 2),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.pale,
                        height: 1.1,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlusPainter extends CustomPainter {
  const _PlusPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppTheme.heroDarkTeal
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    final cx = size.width / 2;
    final cy = size.height / 2;
    canvas
      ..drawLine(Offset(cx, 2), Offset(cx, size.height - 2), paint)
      ..drawLine(Offset(2, cy), Offset(size.width - 2, cy), paint);
  }

  @override
  bool shouldRepaint(covariant _PlusPainter oldDelegate) => false;
}

class _ShellNavItem extends StatelessWidget {
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ShellNavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppTheme.accentAmber : AppTheme.pale;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 14, 4, 10),
          child: Column(
            children: [
              Icon(
                selected ? selectedIcon : icon,
                size: 22,
                color: fg,
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: fg,
                        height: 1.1,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
