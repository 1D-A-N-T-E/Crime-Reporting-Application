import 'package:supabase_flutter/supabase_flutter.dart';

class ReportService {
  final supabase = Supabase.instance.client;

  /// Publishes an event. A successful return means the `events` insert finished.
  Future<void> addReport({
    required String title,
    required String description,
    required String category,
    required String location,
    required int countryId,
    int? eventTypeId,
    double? latitude,
    double? longitude,
  }) async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) {
      throw const AuthException('Lai ziņotu par notikumu, pieslēdzies kontam.');
    }
    if (eventTypeId == null || latitude == null || longitude == null) {
      throw ArgumentError('Notikuma veids un atrašanās vieta ir obligāti.');
    }

    final now = DateTime.now().toUtc();
    await supabase.from('events').insert({
      'reporter_user_id': userId,
      'event_type_id': eventTypeId,
      'address': location,
      'latitude': latitude,
      'longitude': longitude,
      'country_id': countryId,
      'created_at': now.toIso8601String(),
      'visible_until': now.add(const Duration(hours: 24)).toIso8601String(),
    });
  }
}
