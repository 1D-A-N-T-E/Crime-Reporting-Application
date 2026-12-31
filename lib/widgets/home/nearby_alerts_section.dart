import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../services/location_service.dart';
import '../../services/notification_service.dart';

/// Parāda ziņojumu kartītes ar reāliem datiem no datubāzes un aprēķinātu attālumu.
class NearbyAlertsSection extends StatefulWidget {
  const NearbyAlertsSection({super.key, this.filterType, this.limit});

  final String? filterType;
  final int? limit;

  @override
  State<NearbyAlertsSection> createState() => _NearbyAlertsSectionState();
}

class _NearbyAlertsSectionState extends State<NearbyAlertsSection> {
  final NotificationService _notificationService = NotificationService();
  final LocationService _locationService = LocationService();

  late Future<List<NotificationModel>> _notificationsFuture;
  Position? _userPosition;
  RealtimeChannel? _eventsChannel;
  Timer? _expiryTimer;
  final Set<String> _votingEvents = {};

  Future<void> _castVote(NotificationModel notification, bool isConfirmed) async {
    final client = Supabase.instance.client;
    if (client.auth.currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lai balsotu, vispirms pieslēdzies.')),
      );
      return;
    }
    setState(() => _votingEvents.add(notification.id));
    try {
      var permission = await _locationService.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await _locationService.requestPermission();
      }
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse) {
        throw Exception('Balsošanai nepieciešama atrašanās vietas atļauja.');
      }
      final position = await _locationService.getCurrentPosition();
      await _notificationService.castVote(
        eventId: notification.id,
        isConfirmed: isConfirmed,
        position: position,
      );
      if (!mounted) return;
      _refreshNotifications();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tavs balsojums ir reģistrēts.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Balsojumu neizdevās reģistrēt: $error')),
      );
    } finally {
      if (mounted) setState(() => _votingEvents.remove(notification.id));
    }
  }

  @override
  void initState() {
    super.initState();
    _loadData();
    _subscribeToEvents();
  }

  void _subscribeToEvents() {
    _eventsChannel = Supabase.instance.client
        .channel('nearby-events-${identityHashCode(this)}')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'events',
          callback: (_) {
            if (!mounted) return;
            _refreshNotifications();
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'event_confirmations',
          callback: (_) {
            if (!mounted) return;
            _refreshNotifications();
          },
        )
        .subscribe();
  }

  @override
  void dispose() {
    _expiryTimer?.cancel();
    final channel = _eventsChannel;
    if (channel != null) {
      Supabase.instance.client.removeChannel(channel);
    }
    super.dispose();
  }

  void _loadData() {
    _notificationsFuture = _fetchNotifications();
    _getUserLocation();
  }

  Future<List<NotificationModel>> _fetchNotifications() async {
    final notifications = await _notificationService.getNotifications(
      userPosition: _userPosition,
      filterType: widget.filterType,
    );
    _scheduleNextExpiry(notifications);
    return notifications;
  }

  void _scheduleNextExpiry(List<NotificationModel> notifications) {
    _expiryTimer?.cancel();
    if (!mounted || notifications.isEmpty) return;

    final nextExpiry = notifications
        .map((notification) => notification.visibleUntil)
        .reduce((a, b) => a.isBefore(b) ? a : b);
    final delay = nextExpiry.difference(DateTime.now());
    final safeDelay = delay < const Duration(seconds: 1)
        ? const Duration(seconds: 1)
        : delay;
    _expiryTimer = Timer(safeDelay, _refreshNotifications);
  }

  void _refreshNotifications() {
    if (!mounted) return;
    setState(() {
      _notificationsFuture = _fetchNotifications();
    });
  }

  Future<void> _getUserLocation() async {
    try {
      final hasPermission = await _locationService.checkPermission();
      if (hasPermission == LocationPermission.always ||
          hasPermission == LocationPermission.whileInUse) {
        final pos = await _locationService.getCurrentPosition();
        if (mounted) {
          setState(() {
            _userPosition = pos;
            _notificationsFuture = _fetchNotifications();
          });
        }
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<NotificationModel>>(
      future: _notificationsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: CircularProgressIndicator(),
            ),
          );
        }

        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Center(
              child: Text(
                'Kļūda ielādējot paziņojumus: ${snapshot.error}',
                style: const TextStyle(color: Colors.redAccent),
              ),
            ),
          );
        }

        var list = snapshot.data ?? [];
        if (widget.limit != null && list.length > widget.limit!) {
          list = list.take(widget.limit!).toList();
        }

        if (list.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color.fromARGB(204, 0, 0, 0),
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Center(
              child: Text(
                'Pašlaik nav neviena paziņojuma jūsu rādiusā.',
                style: TextStyle(color: Colors.white70, fontSize: 16),
              ),
            ),
          );
        }

        return ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: list.length,
          separatorBuilder: (context, index) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final notification = list[index];
            final distanceStr =
                notification.calculateDistanceString(_userPosition);
            final currentUserId = Supabase.instance.client.auth.currentUser?.id;
            final canVote = currentUserId != null &&
                notification.reporterUserId != currentUserId &&
                notification.myVote == null;

            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color.fromARGB(204, 0, 0, 0),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                  // Ikona vizuāli apzīmē ziņojuma veidu.
                  Padding(
                    padding: const EdgeInsets.all(6),
                    child: Container(
                      height: 48,
                      width: 48,
                      decoration: BoxDecoration(
                        color: notification.displayColor,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        notification.iconData,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                  ),

                  const SizedBox(width: 12),

                  // Ziņojuma nosaukums, adrese un laiks.
                  Expanded(
                    flex: 3,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          notification.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          notification.address,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white70, fontSize: 13),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          notification.timeAgo(),
                          style: const TextStyle(color: Colors.white54, fontSize: 12),
                        ),
                      ],
                    ),
                  ),

                  // Aptuvenais attālums.
                  Expanded(
                    flex: 2,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Icon(
                            Icons.arrow_forward_ios,
                            color: Colors.white54,
                            size: 16,
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.green.shade700,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              distanceStr,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Apstiprināti: ${notification.confirmationCount}  ·  Noraidīti: ${notification.rejectionCount}',
                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ),
                      if (notification.myVote != null)
                        Text(
                          notification.myVote! ? 'Tu apstiprināji' : 'Tu noraidīji',
                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                        )
                      else if (canVote) ...[
                        TextButton(
                          onPressed: _votingEvents.contains(notification.id)
                              ? null
                              : () => _castVote(notification, true),
                          child: const Text('Apstiprināt', style: TextStyle(color: Colors.greenAccent)),
                        ),
                        TextButton(
                          onPressed: _votingEvents.contains(notification.id)
                              ? null
                              : () => _castVote(notification, false),
                          child: const Text('Noliegt', style: TextStyle(color: Colors.redAccent)),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
