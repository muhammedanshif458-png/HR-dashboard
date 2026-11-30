class AttendanceRequestItem {
  final String id;
  final String employeeId;
  final String employeeName;
  final String employeeRefId;
  final String department;
  final String designation;
  final String requestType; // 'CORRECTION', 'REGULARISATION'
  final String date;
  final String? checkInTime;
  final String? checkOutTime;
  final String reason;
  final String status; // 'PENDING', 'APPROVED', 'REJECTED'
  final DateTime createdAt;

  const AttendanceRequestItem({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    this.employeeRefId = '',
    this.department = '',
    this.designation = '',
    required this.requestType,
    required this.date,
    this.checkInTime,
    this.checkOutTime,
    required this.reason,
    required this.status,
    required this.createdAt,
  });

  factory AttendanceRequestItem.fromJson(Map<String, dynamic> json) {
    String empId = '';
    String empName = '';
    String empRef = '';
    String dept = '';
    String desig = '';

    if (json['employee'] is Map) {
      final emp = json['employee'] as Map;
      empRef = (emp['_id'] ?? emp['id'] ?? '').toString();
      empId = emp['employeeId']?.toString() ?? empRef;
      empName = emp['name']?.toString() ?? '';
      if (empName.isEmpty && emp['firstName'] != null) {
        empName = '${emp['firstName']} ${emp['lastName'] ?? ''}'.trim();
      }
      dept = emp['department']?.toString() ?? '';
      desig = emp['designation']?.toString() ?? '';
    } else {
      empId = json['employee']?.toString() ?? '';
    }

    DateTime created;
    try {
      created = json['createdAt'] != null
          ? DateTime.parse(json['createdAt'].toString())
          : DateTime.now();
    } catch (_) {
      created = DateTime.now();
    }

    return AttendanceRequestItem(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      employeeId: empId,
      employeeName: empName.isNotEmpty ? empName : empId,
      employeeRefId: empRef,
      department: dept,
      designation: desig,
      requestType: (json['requestType'] ?? 'CORRECTION').toString().toUpperCase(),
      date: json['date']?.toString() ?? '',
      checkInTime: json['checkInTime']?.toString(),
      checkOutTime: json['checkOutTime']?.toString(),
      reason: json['reason']?.toString() ?? '',
      status: (json['status'] ?? 'PENDING').toString().toUpperCase(),
      createdAt: created,
    );
  }
}
