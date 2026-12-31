import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../features/models/event_type.dart';

class NotificationModel {
  final String id;
  final String title;
  final String address;
  final DateTime createdAt;
  final DateTime visibleUntil;
  final double? latitude;
  final double? longitude;
  final String? reporterUserId;
  final EventType? eventType;
  final int confirmationCount;
  final int rejectionCount;
  final bool? myVote;

  const NotificationModel({
    required this.id,
    required this.title,
    required this.address,
    required this.createdAt,
    required this.visibleUntil,
    this.latitude,
    this.longitude,
    this.reporterUserId,
    this.eventType,
    this.confirmationCount = 0,
    this.rejectionCount = 0,
    this.myVote,
  });

  String timeAgo() {
    final difference = DateTime.now().difference(createdAt);
    if (difference.inMinutes < 1) return 'tikko';
    if (difference.inMinutes < 60) return 'pirms ${difference.inMinutes} min';
    if (difference.inHours < 24) return 'pirms ${difference.inHours} st';
    return 'pirms ${difference.inDays} d';
  }

  String calculateDistanceString(Position? userPosition) {
    if (userPosition == null || latitude == null || longitude == null) {
      return 'attālums nav zināms';
    }
    final meters = Geolocator.distanceBetween(
      userPosition.latitude,
      userPosition.longitude,
      latitude!,
      longitude!,
    );
    if (meters < 1000) return '≈ ${meters.round()} m';
    return '≈ ${(meters / 1000).toStringAsFixed(1)} km';
  }

  IconData get iconData => eventType?.iconData ?? Icons.warning_amber_rounded;
  Color get displayColor => eventType?.displayColor ?? Colors.redAccent;
}

class NotificationService {
  final supabase = Supabase.instance.client;

  /// Returns active events created by this user or within the user's radius.
  Future<List<NotificationModel>> getNotifications({
    Position? userPosition,
    double maxRadiusKm = 10.0,
    String? filterType,
  }) async {
    final currentUserId = supabase.auth.currentUser?.id;
    if (currentUserId != null && filterType != 'my_alerts') {
      final profile = await supabase
          .from('Users')
          .select('notification_radius_km')
          .eq('id', currentUserId)
          .maybeSingle();
      final radius = profile?['notification_radius_km'];
      if (radius is num && [5, 10, 15].contains(radius.toInt())) {
        maxRadiusKm = radius.toDouble();
      }
    }
    if (filterType == 'my_alerts' && currentUserId == null) return [];
    var query = supabase
        .from('events')
        .select('*, event_types(*), event_confirmations(is_confirmed, voter_user_id)')
        .gt('visible_until', DateTime.now().toUtc().toIso8601String());

    if (filterType == 'my_alerts' && currentUserId != null) {
      query = query.eq('reporter_user_id', currentUserId);
    }

    final rows = await query.order('created_at', ascending: false);
    final notifications = <NotificationModel>[];

    for (final item in rows) {
      EventType? eventType;
      final typeData = item['event_types'];
      if (typeData is Map<String, dynamic>) {
        try {
          eventType = EventType.fromJson(typeData);
        } catch (_) {
          // Keep the event visible with a generic icon if its category is stale.
        }
      }

      final createdAt = DateTime.tryParse(item['created_at']?.toString() ?? '') ?? DateTime.now();
      final confirmations = (item['event_confirmations'] as List<dynamic>?) ?? const [];
      final votes = confirmations.whereType<Map<String, dynamic>>().toList();
      Map<String, dynamic>? myVoteRow;
      for (final vote in votes) {
        if (vote['voter_user_id'] == currentUserId) {
          myVoteRow = vote;
          break;
        }
      }

      notifications.add(NotificationModel(
        id: item['id']?.toString() ?? '',
        title: eventType?.name.isNotEmpty == true
            ? eventType!.name
            : item['address']?.toString() ?? 'Notikums',
        address: item['address']?.toString() ?? 'Atrašanās vieta nav norādīta',
        createdAt: createdAt,
        visibleUntil: DateTime.tryParse(item['visible_until']?.toString() ?? '') ?? createdAt,
        latitude: (item['latitude'] as num?)?.toDouble(),
        longitude: (item['longitude'] as num?)?.toDouble(),
        reporterUserId: item['reporter_user_id']?.toString(),
        eventType: eventType,
        confirmationCount: votes.where((vote) => vote['is_confirmed'] == true).length,
        rejectionCount: votes.where((vote) => vote['is_confirmed'] == false).length,
        myVote: myVoteRow?['is_confirmed'] as bool?,
      ));
    }

    if (filterType == 'my_alerts') return notifications;

    return notifications.where((notification) {
      if (currentUserId != null && notification.reporterUserId == currentUserId) {
        return true;
      }
      if (userPosition == null || notification.latitude == null || notification.longitude == null) {
        return false;
      }
      final meters = Geolocator.distanceBetween(
        userPosition.latitude,
        userPosition.longitude,
        notification.latitude!,
        notification.longitude!,
      );
      return meters <= maxRadiusKm * 1000;
    }).toList();
  }

  Future<void> castVote({
    required String eventId,
    required bool isConfirmed,
    required Position position,
  }) async {
    await supabase.rpc('cast_event_vote', params: {
      'p_event_id': eventId,
      'p_is_confirmed': isConfirmed,
      'p_latitude': position.latitude,
      'p_longitude': position.longitude,
    });
  }
}
