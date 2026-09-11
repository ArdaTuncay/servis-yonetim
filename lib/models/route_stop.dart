import 'student.dart';

class RouteStop {
  final String id;
  final String routeId;
  final String studentId;
  final int sequenceNo;
  final Student? student;

  RouteStop({
    required this.id,
    required this.routeId,
    required this.studentId,
    required this.sequenceNo,
    this.student,
  });

  factory RouteStop.fromMap(Map<String, dynamic> map) {
    final studentMap = map['student'] as Map<String, dynamic>?;
    return RouteStop(
      id: map['id'] as String,
      routeId: map['route_id'] as String,
      studentId: map['student_id'] as String,
      sequenceNo: map['sequence_no'] as int,
      student: studentMap != null ? Student.fromMap(studentMap) : null,
    );
  }
}
