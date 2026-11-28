import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:test1/features/profile/profile_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth/login_screen.dart';
import 'auth/register_screen.dart';
import 'widgets/app_navigation_bar.dart';
import 'widgets/home/important_notice_widget.dart';
import 'widgets/home/nearby_alerts_section.dart';
import 'widgets/report_category_widget.dart';
import 'features/splash/splash_screen.dart';
import 'features/notifications/notifications_screen.dart';
import 'features/events/event_types_screen.dart';
import 'features/events/add_event.dart';
import 'features/models/event_type.dart';


/// Palaiž SafeZone lietotni.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: 'https://awjhgmrxsixmjxwucbuw.supabase.co',
    publishableKey: 'sb_publishable_hTQiCVcp6p7afDEejnKv2Q_n9QecPLU',
  );

  runApp(const MyApp());
}

/// Nosaka lietotnes maršrutus un katram no tiem atbilstošo ekrānu.
final GoRouter _router = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => const HomeScreen(),
    ),
    GoRoute(
      path: '/login',
      builder: (context, state) => const LoginScreen(),
    ),
    GoRoute(
      path: '/register',
      builder: (context, state) => const RegisterScreen(),
    ),
     GoRoute(
      path: '/splash',
      builder: (context, state) => const SplashScreen(),
    ),
         GoRoute(
      path: '/profile',
      builder: (context, state) => const ProfileScreen(),
    ),
     GoRoute(
      path: '/notifications',
      builder: (context, state) => const NotificationsScreen(),
    ),
    GoRoute(
  path: '/Addevent',
  builder: (context, state) {
    final selectedType = state.extra;
    return AddEvent(
      initialEventType:
          selectedType is EventType ? selectedType : null,
    );
  },
),

GoRoute(
  path: '/events',
  builder: (context, state) {
    return EventTypesScreen();
  },
),
  ],
);

/// Lietotnes saknes komponents, kas pieslēdz GoRouter.
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Maršrutēšana tiek nodota MaterialApp, izmantojot GoRouter konfigurāciju.
    return MaterialApp.router(
      title: 'SafeZone',
      routerConfig: _router,
      theme: ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: const Color(0xFF07131D),

  appBarTheme: const AppBarTheme(
    backgroundColor: Color(0xFF07131D),
    foregroundColor: Colors.white,
  ),
),
    );
  }
}

/// Sākuma ekrāns ar svarīgo paziņojumu un tuvākajiem brīdinājumiem.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      
      // Lietotnes nosaukums ekrāna augšdaļā.
      appBar: AppBar(
        title: const Text('SafeZone'),
      ),
      // Aizsargā saturu no sistēmas joslām un ļauj to ritināt.
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Izceļ lietotājam svarīgu ārkārtas paziņojumu.
              
              const ImportantNoticeWidget(),
              // Parāda pieejamās ziņojumu kategorijas.
              Container(
              width: double.infinity,
              height: 130,
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: const Color.fromARGB(233, 27, 25, 25),
                borderRadius: BorderRadius.circular(25),
      ),
      child: ReportCategoryWidget(
                icon: Icons.podcasts,
                teksts: String.fromCharCode(5),
                color: Colors.blue,
              ), 
    ),
             
              // Sadaļas virsraksts tuvāko brīdinājumu sarakstam.
              const Padding(
                padding: EdgeInsets.only(top: 25, bottom: 10),
                child: Text(
                  'Tuvākie brīdinājumi',
                  style: TextStyle(
                    color: Colors.black87,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              // Attēlo tuvākā brīdinājuma informāciju.
              const NearbyAlertsSection(),
            ],
          ),
        ),
      ),
      // Norāda, ka apakšējā navigācijā izvēlēta sākumlapa.
      bottomNavigationBar: const AppNavigationBar(selectedIndex: 0),
    );
  }
}
