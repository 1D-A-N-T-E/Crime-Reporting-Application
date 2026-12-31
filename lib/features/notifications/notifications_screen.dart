import 'package:flutter/material.dart';
import '../../widgets/app_navigation_bar.dart';
import '../../widgets/home/nearby_alerts_section.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  // Aktīvais filtrs: 'all' (Visi), 'my_alerts' (Mani brīdinājumi), 'system' (Sistēma)
  String _activeFilter = 'all';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF101F2B),
      appBar: AppBar(
        title: const Text('Paziņojumi'),
        backgroundColor: const Color(0xFF101F2B),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Filtra pogas
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => setState(() => _activeFilter = 'all'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _activeFilter == 'all'
                            ? Colors.redAccent
                            : const Color.fromARGB(20, 232, 236, 239),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                      child: const Text('Visi'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => setState(() => _activeFilter = 'my_alerts'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _activeFilter == 'my_alerts'
                            ? Colors.redAccent
                            : const Color.fromARGB(20, 232, 236, 239),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                      child: const Text(
                        'Mani brīdinājumi',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => setState(() => _activeFilter = 'system'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _activeFilter == 'system'
                            ? Colors.redAccent
                            : const Color.fromARGB(20, 232, 236, 239),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                      child: const Text('Sistēma'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 25),

              // Dinamiska paziņojumu sadaļa no DB
              if (_activeFilter == 'system')
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color.fromARGB(204, 0, 0, 0),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: const Center(
                    child: Text(
                      'Sistēmas paziņojumu pagaidām nav.',
                      style: TextStyle(color: Colors.white70, fontSize: 15),
                    ),
                  ),
                )
              else
                NearbyAlertsSection(
                  key: ValueKey(_activeFilter),
                  filterType: _activeFilter == 'my_alerts' ? 'my_alerts' : null,
                ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: const AppNavigationBar(
        selectedIndex: 3,
      ),
    );
  }
}
