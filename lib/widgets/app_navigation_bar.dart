import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Kopīga apakšējā navigācijas josla lietotnes ekrāniem.
class AppNavigationBar extends StatelessWidget {
  const AppNavigationBar({required this.selectedIndex, super.key});

  /// Indekss, kas norāda pašlaik izvēlēto navigācijas vienumu.
  final int selectedIndex;

  @override
  Widget build(BuildContext context) {
    final isLoggedIn = Supabase.instance.client.auth.currentUser != null;

    if (!isLoggedIn) {
      // Nereģistrēts (nepieslēdzies) lietotājs redz tikai: Sākums, Mape, Paziņojumi.
      int effectiveIndex = selectedIndex;
      if (selectedIndex == 3) {
        effectiveIndex = 2; // Paziņojumi
      } else if (effectiveIndex > 2) {
        effectiveIndex = 0; // Noklusējums uz Sākumu
      }

      return BottomNavigationBar(
        currentIndex: effectiveIndex,
        type: BottomNavigationBarType.fixed,
        backgroundColor: const Color.fromARGB(222, 7, 7, 7),
        onTap: (index) {
          switch (index) {
            case 0:
              context.go('/');
              break;
            case 1:
              context.go('/map');
              break;
            case 2:
              context.go('/notifications');
              break;
          }
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home),
            label: 'Sākums',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.map),
            label: 'Mape',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.notifications),
            label: 'Paziņojumi',
          ),
        ],
      );
    }

    // Reģistrēts lietotājs redz visas 5 sadaļas.
    int effectiveIndex = selectedIndex;
    if (effectiveIndex >= 5) effectiveIndex = 0;

    return BottomNavigationBar(
      currentIndex: effectiveIndex,
      type: BottomNavigationBarType.fixed,
      backgroundColor: const Color.fromARGB(222, 7, 7, 7),
      onTap: (index) {
        switch (index) {
          case 0:
            context.go('/');
            break;
          case 1:
            context.go('/map');
            break;
          case 2:
            context.go('/Addevent');
            break;
          case 3:
            context.go('/notifications');
            break;
          case 4:
            context.go('/profile');
            break;
        }
      },
      items: const [
        BottomNavigationBarItem(
          icon: Icon(Icons.home),
          label: 'Sākums',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.map),
          label: 'Mape',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.add_circle),
          label: 'Add',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.notifications),
          label: 'Paziņojumi',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.account_circle_sharp),
          label: 'Profils',
        ),
      ],
    );
  }
}
