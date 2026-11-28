import 'package:supabase_flutter/supabase_flutter.dart';
import '../features/models/event_type.dart';

class EventTypeService {
  final supabase = Supabase.instance.client;

  Future<List<EventType>> getEventTypes() async {
    final response = await supabase
        .from('event_types')
        .select()
        .order('id');

    return response
        .map((item) => EventType.fromJson(item))
        .toList();
  }
}