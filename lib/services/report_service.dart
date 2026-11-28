
import 'package:supabase_flutter/supabase_flutter.dart';

class ReportService {
  final supabase = Supabase.instance.client;

  Future<void> addReport({
    required String title,
    required String description,
    required String category,
    required String location,
  }) async {
    await supabase.from('reports').insert({
      'user_id': supabase.auth.currentUser?.id,
      'title': title,
      'description': description,
      'category': category,
      'location': location,
    });
  }
}
