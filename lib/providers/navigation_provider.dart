import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/browser_history.dart';

/// Coordinates in-app tab navigation, route stack tracking, Android system back,
/// and Web multi-entry browser history (`window.history`) so pressing the
/// browser Back button steps back inside ResaleHub instead of exiting the site.
class NavigationProvider extends ChangeNotifier {
  final GlobalKey<NavigatorState> navigatorKey;
  ValueChanged<String>? onSyncCategory;

  int _currentTabIndex = 0;
  bool _tabHasHistorySlot = false;
  String _selectedCategory = 'All';
  bool _categoryHasHistorySlot = false;
  final List<Route<dynamic>> _allRoutes = <Route<dynamic>>[];
  final List<PageRoute<dynamic>> _pageRoutes = <PageRoute<dynamic>>[];

  int _initialPageBaseline = 1;
  int _browserDepth = 0;
  int _pendingProgrammaticBacks = 0;
  bool _isHandlingBrowserEvent = false;
  bool _reconcileScheduled = false;
  bool _webHistoryInitialized = false;

  late final NavigatorObserver navigatorObserver = _AppNavigatorObserver(this);

  NavigationProvider({required this.navigatorKey});

  int get currentTabIndex => _currentTabIndex;
  String get selectedCategory => _selectedCategory;

  /// Number of pushed full-screen pages above the initial landing page.
  int get pushedPageCount {
    final count = _pageRoutes.length - _initialPageBaseline;
    return count > 0 ? count : 0;
  }

  /// Desired browser history depth relative to the landing entry (`0`).
  /// Non-home tabs share one slot and non-'All' categories share one slot, so
  /// pressing Back steps cleanly back to 'All' deals on Explore Deals.
  int get desiredBrowserDepth =>
      pushedPageCount +
      (_tabHasHistorySlot ? 1 : 0) +
      (_categoryHasHistorySlot ? 1 : 0);

  String get currentLocation {
    if (pushedPageCount > 0 && _pageRoutes.isNotEmpty) {
      final name = _pageRoutes.last.settings.name;
      if (name != null && name.isNotEmpty && name != '/') {
        return name;
      }
      return '/details';
    }
    if (_currentTabIndex != 0) {
      return _pathForTab(_currentTabIndex);
    }
    if (_selectedCategory != 'All') {
      return '/?category=${Uri.encodeQueryComponent(_selectedCategory)}';
    }
    return '/';
  }

  static String _pathForTab(int index) {
    switch (index) {
      case 1:
        return '/chats';
      case 2:
        return '/my-ads';
      case 3:
        return '/account';
      case 0:
      default:
        return '/';
    }
  }

  static int? tabForPath(String path) {
    switch (path) {
      case '/chats':
        return 1;
      case '/my-ads':
        return 2;
      case '/account':
        return 3;
      default:
        return null;
    }
  }

  /// Initializes multi-entry browser history on Flutter Web after first mount.
  Future<void> initWebHistory({String initialLocation = '/'}) async {
    if (!kIsWeb || _webHistoryInitialized) return;
    _webHistoryInitialized = true;
    await SystemNavigator.selectMultiEntryHistory();
    _browserDepth = 0;
    await SystemNavigator.routeInformationUpdated(
      uri: Uri.parse(initialLocation),
      state: <String, dynamic>{'depth': 0},
      replace: true,
    );
  }

  /// Sets initial tab without pushing a new browser history entry (used when
  /// booting directly from `/chats`, `/my-ads`, or `/account`).
  void seedInitialTab(int index) {
    if (index < 0 || index > 3) return;
    _currentTabIndex = index;
    _tabHasHistorySlot = false;
  }

  /// Switches the active tab in `MainNavigationShell` and syncs browser history.
  void setTabIndex(int index) {
    if (index < 0 || index > 3 || index == _currentTabIndex) return;
    _currentTabIndex = index;
    if (index == 0) {
      _tabHasHistorySlot = false;
    } else if (_webHistoryInitialized || !kIsWeb) {
      _tabHasHistorySlot = true;
    }
    notifyListeners();
    _updateAndroidBackRegistration();

    if (!kIsWeb || !_webHistoryInitialized || _isHandlingBrowserEvent) return;

    final desired = desiredBrowserDepth;
    final location = currentLocation;
    if (desired > _browserDepth) {
      // Moved from Home (0) -> Tab (1/2/3): push synchronously during user tap.
      while (_browserDepth < desired) {
        _browserDepth++;
        SystemNavigator.routeInformationUpdated(
          uri: Uri.parse(location),
          state: <String, dynamic>{'depth': _browserDepth},
          replace: false,
        );
      }
    } else if (desired == _browserDepth) {
      // Switched between non-home tabs (e.g. Chats -> My Ads -> Account) or
      // returned to Home after refreshing on a sub-tab: replace in place.
      SystemNavigator.routeInformationUpdated(
        uri: Uri.parse(location),
        state: <String, dynamic>{'depth': _browserDepth},
        replace: true,
      );
    } else {
      // Tapped Explore Deals (0) directly from another tab: step history back.
      _scheduleBrowserReconcile();
    }
  }

  /// Seeds initial category without pushing a new browser history entry
  /// (used when booting directly from `/?category=Hotels`).
  void seedInitialCategory(String category) {
    final clean = category.trim();
    if (clean.isEmpty || clean == 'All') return;
    _selectedCategory = clean;
    _categoryHasHistorySlot = false;
    onSyncCategory?.call(_selectedCategory);
  }

  /// Records a user-initiated category change (e.g. clicking 'Hotels', 'Venues')
  /// and syncs browser/system back history so Back returns to 'All'.
  void onUserSelectedCategory(String category) {
    final clean = category.trim().isEmpty ? 'All' : category.trim();
    if (_selectedCategory == clean) return;
    _selectedCategory = clean;
    if (clean == 'All') {
      _categoryHasHistorySlot = false;
    } else if (_webHistoryInitialized || !kIsWeb) {
      _categoryHasHistorySlot = true;
    }
    _updateAndroidBackRegistration();

    if (!kIsWeb || !_webHistoryInitialized || _isHandlingBrowserEvent) return;

    final desired = desiredBrowserDepth;
    final location = currentLocation;
    if (desired > _browserDepth) {
      while (_browserDepth < desired) {
        _browserDepth++;
        SystemNavigator.routeInformationUpdated(
          uri: Uri.parse(location),
          state: <String, dynamic>{'depth': _browserDepth},
          replace: false,
        );
      }
    } else if (desired == _browserDepth) {
      // Switching across categories (e.g. Hotels -> Venues -> Photography):
      // replace in place so Browser Back returns directly to 'All'.
      SystemNavigator.routeInformationUpdated(
        uri: Uri.parse(location),
        state: <String, dynamic>{'depth': _browserDepth},
        replace: true,
      );
    } else {
      // Tapped 'All' chip directly after filtering: step history back.
      _scheduleBrowserReconcile();
    }
  }

  void _setCategoryFromHistory(String category) {
    final clean = category.trim().isEmpty ? 'All' : category.trim();
    _categoryHasHistorySlot = clean != 'All' && _browserDepth > 0;
    if (_selectedCategory != clean) {
      _selectedCategory = clean;
      onSyncCategory?.call(clean);
    }
    _updateAndroidBackRegistration();
  }

  void _setTabFromHistory(int index) {
    _tabHasHistorySlot = index != 0 && _browserDepth > 0;
    if (_currentTabIndex == index) return;
    _currentTabIndex = index;
    notifyListeners();
    _updateAndroidBackRegistration();
  }

  void _updateAndroidBackRegistration() {
    if (kIsWeb) return;
    final canHandle = _allRoutes.length > 1 ||
        pushedPageCount > 0 ||
        _currentTabIndex != 0 ||
        _selectedCategory != 'All';
    SystemNavigator.setFrameworkHandlesBack(canHandle);
  }

  // ---------------------------------------------------------------------------
  // System & Browser Back / Forward Handlers
  // ---------------------------------------------------------------------------

  /// Handles Android hardware/gesture Back events.
  Future<bool> handleSystemPopRoute() async {
    final nav = navigatorKey.currentState;
    if (nav != null && nav.canPop()) {
      await nav.maybePop();
      return true;
    }
    if (_currentTabIndex != 0) {
      _setTabFromHistory(0);
      return true;
    }
    if (_selectedCategory != 'All') {
      _setCategoryFromHistory('All');
      return true;
    }
    return false;
  }

  /// Handles Web Browser Back / Forward (`popstate` -> `pushRouteInformation`).
  Future<bool> handleBrowserRouteInformation(
    RouteInformation routeInformation,
  ) async {
    if (!kIsWeb) return false;

    if (_pendingProgrammaticBacks > 0) {
      _pendingProgrammaticBacks--;
      return true;
    }

    final stateMap = routeInformation.state;
    final int? targetDepth = stateMap is Map
        ? (stateMap['depth'] is num ? (stateMap['depth'] as num).toInt() : null)
        : null;

    // 1. Browser Back button pressed (or back to root entry 0)
    final effectiveTarget = targetDepth ?? 0;
    if (effectiveTarget < _browserDepth) {
      int stepsBack = _browserDepth - effectiveTarget;
      _browserDepth = effectiveTarget;
      _isHandlingBrowserEvent = true;
      try {
        final nav = navigatorKey.currentState;
        // Close any open modal dialog / bottom sheet first so UI matches root/page.
        while (nav != null &&
            nav.canPop() &&
            _allRoutes.isNotEmpty &&
            _allRoutes.last is! PageRoute) {
          nav.pop();
        }

        while (stepsBack > 0) {
          if (pushedPageCount > 0 && nav != null && nav.canPop()) {
            nav.pop();
            stepsBack--;
          } else if (_currentTabIndex != 0) {
            _setTabFromHistory(0);
            stepsBack--;
          } else if (_selectedCategory != 'All') {
            _setCategoryFromHistory('All');
            stepsBack--;
          } else {
            break;
          }
        }
      } finally {
        _isHandlingBrowserEvent = false;
        _updateAndroidBackRegistration();
      }
      return true;
    }

    // 2. Browser Forward button pressed (or manual URL change in address bar)
    final uri = routeInformation.uri;
    final path = uri.path.isEmpty ? '/' : uri.path;
    final fullLocation = uri.hasQuery ? '$path?${uri.query}' : path;

    _isHandlingBrowserEvent = true;
    try {
      if (targetDepth != null) {
        _browserDepth = targetDepth;
      } else {
        _browserDepth++;
      }

      final tabIdx = tabForPath(path);
      final nav = navigatorKey.currentState;
      if (tabIdx != null) {
        while (pushedPageCount > 0 && nav != null && nav.canPop()) {
          nav.pop();
        }
        _setTabFromHistory(tabIdx);
      } else if (path == '/') {
        while (pushedPageCount > 0 && nav != null && nav.canPop()) {
          nav.pop();
        }
        _setTabFromHistory(0);
        final cat = uri.queryParameters['category'] ?? 'All';
        _setCategoryFromHistory(cat);
      } else if (nav != null) {
        nav.pushNamed(fullLocation);
      }
    } finally {
      _isHandlingBrowserEvent = false;
      _updateAndroidBackRegistration();
    }
    return true;
  }

  // ---------------------------------------------------------------------------
  // NavigatorObserver callbacks
  // ---------------------------------------------------------------------------

  void _onDidPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _allRoutes.add(route);
    if (route is PageRoute<dynamic>) {
      _pageRoutes.add(route);
      if (previousRoute == null) {
        // Initial boot route(s)
        _initialPageBaseline = _pageRoutes.length;
      } else if (kIsWeb && _webHistoryInitialized && !_isHandlingBrowserEvent) {
        final desired = desiredBrowserDepth;
        final location = currentLocation;
        if (desired > _browserDepth) {
          while (_browserDepth < desired) {
            _browserDepth++;
            SystemNavigator.routeInformationUpdated(
              uri: Uri.parse(location),
              state: <String, dynamic>{'depth': _browserDepth},
              replace: false,
            );
          }
        } else {
          SystemNavigator.routeInformationUpdated(
            uri: Uri.parse(location),
            state: <String, dynamic>{'depth': _browserDepth},
            replace: true,
          );
        }
      }
    }
    _updateAndroidBackRegistration();
  }

  void _onDidPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _allRoutes.remove(route);
    if (route is PageRoute<dynamic>) {
      _pageRoutes.remove(route);
      if (_pageRoutes.length < _initialPageBaseline && _pageRoutes.isNotEmpty) {
        _initialPageBaseline = _pageRoutes.length;
      }
      if (kIsWeb && _webHistoryInitialized && !_isHandlingBrowserEvent) {
        _scheduleBrowserReconcile();
      }
    }
    _updateAndroidBackRegistration();
  }

  void _onDidRemove(Route<dynamic> route) {
    _allRoutes.remove(route);
    if (route is PageRoute<dynamic>) {
      _pageRoutes.remove(route);
      if (_pageRoutes.length < _initialPageBaseline && _pageRoutes.isNotEmpty) {
        _initialPageBaseline = _pageRoutes.length;
      }
      if (kIsWeb && _webHistoryInitialized && !_isHandlingBrowserEvent) {
        _scheduleBrowserReconcile();
      }
    }
    _updateAndroidBackRegistration();
  }

  void _onDidReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (oldRoute != null) {
      final allIdx = _allRoutes.indexOf(oldRoute);
      if (allIdx >= 0 && newRoute != null) {
        _allRoutes[allIdx] = newRoute;
      } else {
        _allRoutes.remove(oldRoute);
        if (newRoute != null) _allRoutes.add(newRoute);
      }
    } else if (newRoute != null) {
      _allRoutes.add(newRoute);
    }

    if (oldRoute is PageRoute<dynamic>) {
      final pageIdx = _pageRoutes.indexOf(oldRoute);
      if (pageIdx >= 0 && newRoute is PageRoute<dynamic>) {
        _pageRoutes[pageIdx] = newRoute;
      } else {
        _pageRoutes.remove(oldRoute);
        if (newRoute is PageRoute<dynamic>) _pageRoutes.add(newRoute);
      }
    } else if (newRoute is PageRoute<dynamic>) {
      _pageRoutes.add(newRoute);
    }

    if (kIsWeb && _webHistoryInitialized && !_isHandlingBrowserEvent) {
      SystemNavigator.routeInformationUpdated(
        uri: Uri.parse(currentLocation),
        state: <String, dynamic>{'depth': _browserDepth},
        replace: true,
      );
    }
    _updateAndroidBackRegistration();
  }

  void _scheduleBrowserReconcile() {
    if (_reconcileScheduled) return;
    _reconcileScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _reconcileScheduled = false;
      if (!kIsWeb || !_webHistoryInitialized || _isHandlingBrowserEvent) return;

      final desired = desiredBrowserDepth;
      final location = currentLocation;
      if (desired < _browserDepth) {
        final delta = _browserDepth - desired;
        _browserDepth = desired;
        _pendingProgrammaticBacks++;
        browserHistoryGo(-delta);
      } else if (desired == _browserDepth) {
        // e.g. AuthScreen popped and CreateListingScreen pushed in same frame
        SystemNavigator.routeInformationUpdated(
          uri: Uri.parse(location),
          state: <String, dynamic>{'depth': _browserDepth},
          replace: true,
        );
      }
    });
  }
}

class _AppNavigatorObserver extends NavigatorObserver {
  final NavigationProvider _controller;

  _AppNavigatorObserver(this._controller);

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _controller._onDidPush(route, previousRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _controller._onDidPop(route, previousRoute);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _controller._onDidRemove(route);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    _controller._onDidReplace(newRoute: newRoute, oldRoute: oldRoute);
  }
}
