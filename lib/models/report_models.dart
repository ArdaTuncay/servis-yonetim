class AttendanceReportRow {
  final String routeName;
  final String studentName;
  final String status;
  final DateTime timestamp;

  AttendanceReportRow({
    required this.routeName,
    required this.studentName,
    required this.status,
    required this.timestamp,
  });
}

class StudentAbsenceSummary {
  final String studentName;
  final int absentDays;

  StudentAbsenceSummary({required this.studentName, required this.absentDays});
}
