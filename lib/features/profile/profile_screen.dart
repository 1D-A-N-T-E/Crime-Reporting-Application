import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../widgets/app_navigation_bar.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final User? _currentUser;
  bool _loading = true;
  String? _firstName;
  String? _lastName;
  String? _email;
  int _score = 5;
  int _reportsCount = 0;
  int _confirmedCount = 0;
  int _deniedCount = 0;
  int _notificationRadiusKm = 10;
  bool _savingRadius = false;

  @override
  void initState() {
    super.initState();
    _currentUser = Supabase.instance.client.auth.currentUser;
    if (_currentUser != null) {
      _fetchUserData();
    } else {
      _loading = false;
    }
  }

  Future<void> _fetchUserData() async {
    final user = _currentUser;
    if (user == null) return;

    try {
      final supabase = Supabase.instance.client;
      _email = user.email;

      // 1. Iegūst lietotāja datus no public.Users tabulas.
      final userResponse = await supabase
          .from('Users')
          .select()
          .eq('id', user.id)
          .maybeSingle();

      if (userResponse != null) {
        _firstName = userResponse['first_name'] as String?;
        _lastName = userResponse['last_name'] as String?;
        final radius = userResponse['notification_radius_km'];
        if (radius is num && [5, 10, 15].contains(radius.toInt())) {
          _notificationRadiusKm = radius.toInt();
        }
      }

      // Rezerves opcija no Supabase lietotāja metadatiem
      _firstName ??= user.userMetadata?['first_name'] as String?;
      _lastName ??= user.userMetadata?['last_name'] as String?;

      // 2. Iegūst lietotāja reitingu no public.user_reputation tabulas.
      final repResponse = await supabase
          .from('user_reputation')
          .select('score')
          .eq('user_id', user.id)
          .maybeSingle();

      if (repResponse != null && repResponse['score'] != null) {
        _score = (repResponse['score'] as num).toInt();
      }

      // 3. Iegūst lietotāja izveidoto ziņojumu skaitu no public.events.
      final eventsResponse = await supabase
          .from('events')
          .select('id, confirmed_at, confirmation_count')
          .eq('reporter_user_id', user.id);

      if (eventsResponse != null) {
        final eventsList = eventsResponse as List;
        _reportsCount = eventsList.length;
        _confirmedCount = eventsList.where((e) => e['confirmed_at'] != null || (e['confirmation_count'] ?? 0) > 0).length;
        _deniedCount = eventsList.where((e) => e['confirmed_at'] == null && (e['confirmation_count'] ?? 0) == 0).length;
      }
    } catch (e) {
      debugPrint('Kļūda ielādējot profila datus: $e');
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _signOut() async {
    await Supabase.instance.client.auth.signOut();
    if (!mounted) return;
    context.go('/');
  }

  Future<void> _chooseNotificationRadius() async {
    final selected = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Paziņojumu rādiuss'),
        children: [
          for (final radius in [5, 10, 15])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, radius),
              child: Text('$radius km'),
            ),
        ],
      ),
    );
    if (selected == null || selected == _notificationRadiusKm) return;

    setState(() => _savingRadius = true);
    try {
      await Supabase.instance.client
          .from('Users')
          .update({'notification_radius_km': selected})
          .eq('id', _currentUser!.id);
      if (!mounted) return;
      setState(() => _notificationRadiusKm = selected);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Paziņojumu rādiuss saglabāts.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Rādiusu neizdevās saglabāt: $error')),
      );
    } finally {
      if (mounted) setState(() => _savingRadius = false);
    }
  }

  Widget buildProfileCard(IconData icon, String title, {String? subtitle, VoidCallback? onTap}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: const Color.fromARGB(96, 50, 47, 47),
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListTile(
        onTap: onTap,
        leading: Icon(icon, color: Colors.white),
        title: Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
          ),
        ),
        subtitle: subtitle != null
            ? Text(subtitle, style: const TextStyle(color: Colors.white70, fontSize: 13))
            : null,
        trailing: const Icon(
          Icons.arrow_forward_ios,
          color: Colors.white,
          size: 16,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_currentUser == null) {
      return Scaffold(
        backgroundColor: const Color(0xFF101F2B),
        appBar: AppBar(
          title: const Text('Profils'),
          backgroundColor: const Color(0xFF101F2B),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(30),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.account_circle, size: 90, color: Colors.white54),
                const SizedBox(height: 20),
                const Text(
                  'Neesi pieslēdzies',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Lai piekļūtu savam profilam un pievienotu brīdinājumus, lūdzu, pieslēdzies savam kontam.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, fontSize: 15),
                ),
                const SizedBox(height: 30),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () => context.go('/login'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.redAccent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    child: const Text('Pieslēgties', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: OutlinedButton(
                    onPressed: () => context.go('/register'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white30),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    child: const Text('Reģistrēties', style: TextStyle(fontSize: 17)),
                  ),
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: const AppNavigationBar(selectedIndex: 4),
      );
    }

    final fullName = (_firstName != null && _firstName!.isNotEmpty) || (_lastName != null && _lastName!.isNotEmpty)
        ? '${_firstName ?? ''} ${_lastName ?? ''}'.trim()
        : (_email ?? 'Lietotājs');

    final initials = fullName.isNotEmpty
        ? fullName.split(' ').map((e) => e.isNotEmpty ? e[0].toUpperCase() : '').take(2).join()
        : 'U';

    final usernameTag = _email != null && _email!.contains('@')
        ? '@${_email!.split('@').first}'
        : '@user';

    return Scaffold(
      backgroundColor: const Color(0xFF101F2B),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Profils',
                          style: TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.logout, color: Colors.redAccent),
                          tooltip: 'Izrakstīties',
                          onPressed: _signOut,
                        ),
                      ],
                    ),
                    const SizedBox(height: 25),

                    // Attēla/Iniciāļu konteiners
                    Container(
                      height: 130,
                      width: 130,
                      decoration: const BoxDecoration(
                        color: Color.fromARGB(255, 75, 76, 77),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          initials.isEmpty ? 'U' : initials,
                          style: const TextStyle(
                            fontSize: 42,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 15),

                    // Lietotāja vārds un uzvārds
                    Text(
                      fullName,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      usernameTag,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: Colors.white70,
                      ),
                    ),
                    const SizedBox(height: 30),

                    // Skaitļu/Statistikas konteiners (dati no DB)
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
                      decoration: BoxDecoration(
                        color: const Color.fromARGB(50, 255, 255, 255),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  '$_reportsCount',
                                  style: const TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'Ziņojumi',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white70,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(height: 40, width: 1, color: Colors.white24),
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  '$_confirmedCount',
                                  style: const TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'Apstiprināti',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white70,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(height: 40, width: 1, color: Colors.white24),
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  '$_deniedCount',
                                  style: const TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'Noliegti',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white70,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 25),

                    // Profila opciju saraksts
                    buildProfileCard(
                      Icons.star,
                      'Mans reitings',
                      subtitle: 'Reitings: $_score / 10',
                    ),
                    buildProfileCard(Icons.notifications, 'Mani brīdinājumi'),
                    buildProfileCard(
                      Icons.radar,
                      'Paziņojumu saņemšanas zona',
                      subtitle: _savingRadius
                          ? 'Saglabā...'
                          : 'Tuvumā: $_notificationRadiusKm km',
                      onTap: _savingRadius ? null : _chooseNotificationRadius,
                    ),
                    buildProfileCard(Icons.settings, 'Iestatījumi'),
                    buildProfileCard(Icons.question_mark, 'Palīdzība'),
                    buildProfileCard(Icons.info, 'Par lietotni'),

                    const SizedBox(height: 15),

                    // Izrakstīšanās poga
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: OutlinedButton.icon(
                        onPressed: _signOut,
                        icon: const Icon(Icons.logout, color: Colors.redAccent),
                        label: const Text(
                          'Izrakstīties',
                          style: TextStyle(color: Colors.redAccent, fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Colors.redAccent),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
      ),
      bottomNavigationBar: const AppNavigationBar(selectedIndex: 4),
    );
  }
}
