// import 'package:firebase_core/firebase_core.dart';
// import 'package:flutter/material.dart';
// import 'package:flutter_application_1/firebase_options.dart';
// import 'package:flutter_application_1/screens/authantication/splash.dart';

// // For mobile
// // Future<void> main() async {
// //   WidgetsFlutterBinding.ensureInitialized();
// //   await Firebase.initializeApp();
// //   runApp(const MyApp());
// // }

// // void main() async {
// //   WidgetsFlutterBinding.ensureInitialized();
// //   await Firebase.initializeApp(

// //     options: FirebaseOptions(
// //       apiKey: "AIzaSyBY5U3XRktxs1WAZmvXZsoOg02ghUUFfKI",
// //       appId: "1:624521405165:android:1677551f7c46cfcd8262e4",
// //       messagingSenderId: "624521405165",
// //       projectId: "saloonf-ba359",
// //     ),
// //   );
// //   runApp(MyApp());
// // }

// final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
// final GlobalKey<ScaffoldMessengerState> messengerKey = GlobalKey<ScaffoldMessengerState>();

// void main() async {
//   WidgetsFlutterBinding.ensureInitialized();
//   await Firebase.initializeApp(
//     options: DefaultFirebaseOptions.currentPlatform, // ✅ web/mobile auto-select
//   );
//   runApp(MyApp());
// }

// class MyApp extends StatelessWidget {
//   const MyApp({super.key});

//   // @override
//   // Widget build(BuildContext context) {
//   //   // return MaterialApp(home: Wrapper());
//   //   return StreamProvider<UserModel?>.value(initialData: UserModel(uid: ''),value: AuthServices().user,child: MaterialApp(debugShowCheckedModeBanner: false,home: Wrapper()),);
//   // }

//   //   @override
//   // Widget build(BuildContext context) {
//   //   return MaterialApp(
//   //     title: 'Firebase Auth Demo',
//   //     debugShowCheckedModeBanner: false,
//   //     home: SplashScreen(),
//   //   );
//   // }

//  @override
//   Widget build(BuildContext context) {
//     return MaterialApp(
//       title: 'MySalon',
//       navigatorKey: navigatorKey,
//       scaffoldMessengerKey: messengerKey,
//       debugShowCheckedModeBanner: false,
//       theme: ThemeData.dark(),
//       home: const SplashScreen(),
//     );
//   }

// }
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_application_1/screens/authantication/functions/loading_overlay.dart';
import 'firebase_options.dart';
import 'screens/authantication/command/splash.dart';
import 'screens/net_disconnect/network_service.dart';
import 'screens/net_disconnect/network_banner.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<ScaffoldMessengerState> messengerKey =
    GlobalKey<ScaffoldMessengerState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    // Firebase offline mode — ignore
  }

  // 🔥 Register navigatorKey for global LoadingOverlay
  LoadingOverlay.setNavigatorKey(navigatorKey);

  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final NetworkService _networkService;
  StreamSubscription<bool>? _sub;
  bool _offline = false;

  @override
  void initState() {
    super.initState();

    _networkService = NetworkService();

    // 🔥 Listen to network changes
    _sub = _networkService.onStatusChange.listen((online) {
      if (!mounted) return;

      setState(() {
        _offline = !online;
      });
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _networkService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,           // REQUIRED for loader
      scaffoldMessengerKey: messengerKey,   // Toasts/snackbars
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(),

      builder: (context, child) {
        return Stack(
          children: [
            // ---- UI lock when offline ----
            AbsorbPointer(
              absorbing: _offline,
              child: ColorFiltered(
                colorFilter: _offline
                    ? const ColorFilter.mode(
                        Colors.grey,
                        BlendMode.saturation,
                      )
                    : const ColorFilter.mode(
                        Colors.transparent,
                        BlendMode.multiply,
                      ),
                child: child,
              ),
            ),

            // ---- Offline banner at bottom ----
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                child: NetworkBanner(offline: _offline),
              ),
            ),
          ],
        );
      },

      home: const SplashScreen(),
    );
  }
}



