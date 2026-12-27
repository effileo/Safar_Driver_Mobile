import 'package:flutter/material.dart';

/// Named route identifiers used across the Safar Driver Mobile app.
class AppRoutes {
  AppRoutes._();

  static const String login = '/login';
  static const String home = '/home';
  static const String tripManifest = '/trips/manifest';
  static const String profile = '/profile';
  static const String ussdSimulator = '/ussd';
  static const String alerts = '/alerts';
  static const String earnings = '/earnings';
  static const String help = '/help';
  static const String changePin = '/profile/change-pin';
}

/// Typed navigation helpers and modal sheet/dialog builders.
class AppRouter {
  AppRouter._();

  static Future<T?> push<T>(BuildContext context, Widget page, {String? routeName}) {
    return Navigator.of(context).push<T>(
      MaterialPageRoute<T>(
        settings: RouteSettings(name: routeName),
        builder: (_) => page,
      ),
    );
  }

  static Future<T?> replaceAll<T>(BuildContext context, Widget page, {String? routeName}) {
    return Navigator.of(context).pushAndRemoveUntil<T>(
      MaterialPageRoute<T>(
        settings: RouteSettings(name: routeName),
        builder: (_) => page,
      ),
      (_) => false,
    );
  }
}
