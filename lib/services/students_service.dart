import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/student.dart';

class StudentsService {
  final SupabaseClient _client = Supabase.instance.client;

  Future<List<Student>> list() async {
    final rows = await _client.from('students').select().order('full_name');
    return (rows as List)
        .map((row) => Student.fromMap(row as Map<String, dynamic>))
        .toList();
  }

  Future<void> create(Student student) async {
    await _client.from('students').insert(
          student.toUpsertMap(companyId: student.companyId),
        );
  }

  Future<void> update(Student student) async {
    await _client
        .from('students')
        .update(student.toUpsertMap(companyId: student.companyId))
        .eq('id', student.id);
  }

  Future<void> delete(String studentId) async {
    await _client.from('students').delete().eq('id', studentId);
  }
}
