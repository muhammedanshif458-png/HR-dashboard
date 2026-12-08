class Staff {
  final String id;
  final String employeeId;
  final String name;
  final String email;
  final String phoneNumber;
  final String department;
  final String role;
  final String joinDate;
  final String status;
  final bool onLeaveToday;
  final String designation;
  final String workMode;
  final double salary;
  final String salaryCurrency;
  final String salaryEffectiveDate;
  final int paidLeaveAllowance;
  final List<SalaryHistoryItem> salaryHistory;
  final String dateOfBirth;
  final bool isDeleted;
  final String? deletedAt;
  final bool isDeactivated;

  Staff({
    required this.id,
    this.employeeId = '',
    required this.name,
    required this.email,
    required this.phoneNumber,
    required this.department,
    required this.role,
    required this.joinDate,
    required this.status,
    required this.onLeaveToday,
    this.designation = '',
    this.workMode = 'Office',
    this.salary = 0.0,
    this.salaryCurrency = 'INR',
    this.salaryEffectiveDate = '',
    this.paidLeaveAllowance = 1,
    this.salaryHistory = const [],
    this.dateOfBirth = '',
    this.isDeleted = false,
    this.deletedAt,
    this.isDeactivated = false,
  });

  /// Whether this employee is active and eligible for new assignments/workflows.
  bool get isActiveForAssignment =>
      !isDeleted && !isDeactivated && status.toLowerCase() == 'active';

  factory Staff.fromJson(Map<String, dynamic> json) {
    final role = (json['role'] ??
            (json['user'] is Map ? json['user']['role'] : null) ??
            'Staff')
        .toString();
    final rawSalary = json['salary'];
    double parsedSalary = 0.0;
    if (rawSalary is num) {
      parsedSalary = rawSalary.toDouble();
    } else if (rawSalary != null) {
      parsedSalary = double.tryParse(rawSalary.toString()) ?? 0.0;
    }

    List<SalaryHistoryItem> history = [];
    if (json['salaryHistory'] is List) {
      history = (json['salaryHistory'] as List)
          .whereType<Map<String, dynamic>>()
          .map(SalaryHistoryItem.fromJson)
          .toList();
    }

    final rawFirst = (json['firstName'] ?? '').toString().trim();
    final rawLast = (json['lastName'] ?? '').toString().trim();
    final rawName = json['name']?.toString().trim();

    String resolvedName;
    if (rawFirst.isNotEmpty &&
        rawLast.isNotEmpty &&
        rawFirst.toLowerCase() == rawLast.toLowerCase()) {
      // Handles single-name employee where lastName was artificially duplicated as firstName
      resolvedName = rawFirst;
    } else if (rawName != null && rawName.isNotEmpty) {
      if (rawFirst.isNotEmpty &&
          rawName.toLowerCase() == '$rawFirst $rawFirst'.toLowerCase()) {
        resolvedName = rawFirst;
      } else {
        resolvedName = rawName;
      }
    } else if (rawFirst.isNotEmpty || rawLast.isNotEmpty) {
      resolvedName = '$rawFirst $rawLast'.trim();
    } else {
      resolvedName = (json['email']?.toString() ?? 'Employee');
    }

    final name = resolvedName;

    final rawDbId = (json['_id'] ?? json['id'] ?? '').toString().trim();
    final rawEmpId = (json['employeeId'] ?? json['employee_id'] ?? '').toString().trim();
    final resolvedId = rawDbId.isNotEmpty ? rawDbId : rawEmpId;
    final resolvedEmpId = rawEmpId.isNotEmpty ? rawEmpId : rawDbId;

    return Staff(
      id: resolvedId,
      employeeId: resolvedEmpId,
      name: name,
      email: (json['email'] ?? '').toString(),
      phoneNumber: (json['phoneNumber'] ?? json['phone'] ?? '').toString(),
      department: (json['department'] ?? 'Unassigned').toString(),
      role: role.toString(),
      joinDate: (json['joinDate'] ?? json['joiningDate'] ?? '').toString(),
      status: (json['status'] ?? 'active').toString().toLowerCase(),
      onLeaveToday:
          json['onLeaveToday'] == true || json['status'] == 'ON_LEAVE',
      designation: (json['designation'] ?? role).toString(),
      workMode: (json['workMode'] ?? 'Office').toString(),
      salary: parsedSalary,
      salaryCurrency: (json['salaryCurrency'] ?? 'INR').toString(),
      salaryEffectiveDate: (json['salaryEffectiveDate'] ??
              json['joinDate'] ??
              json['joiningDate'] ??
              '')
          .toString(),
      paidLeaveAllowance:
          int.tryParse(json['paidLeaveAllowance']?.toString() ?? '') ?? 1,
      salaryHistory: history,
      dateOfBirth: _normalizeDobForModel(json['dateOfBirth'] ?? json['dob']),
      isDeleted: json['isDeleted'] == true,
      deletedAt: json['deletedAt']?.toString(),
      isDeactivated: json['isDeactivated'] == true ||
          (json['status'] ?? '').toString().toLowerCase() == 'inactive',
    );
  }

  static ({int year, int month, int day})? _validatedCalendarParts(
      int? y, int? m, int? d) {
    if (y == null || m == null || d == null) return null;
    if (m < 1 || m > 12 || d < 1 || d > 31) return null;
    final candidate = DateTime.utc(y, m, d);
    if (candidate.year != y || candidate.month != m || candidate.day != d) {
      return null;
    }
    return (year: y, month: m, day: d);
  }

  /// Parses ISO (`YYYY-MM-DD`, `YYYY-MM-DDTHH:mm:ss...`), slash, or DD-MM-YYYY
  /// calendar dates without timezone day-shift bugs.
  static ({int year, int month, int day})? parseCalendarDateParts(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    final isoDateMatch = RegExp(
      r'^(\d{4})-(\d{1,2})-(\d{1,2})(?:$|T00:00:00(?:\.\d+)?Z?$|[T\s]\d{2}:\d{2}(?::\d{2}(?:\.\d+)?)?$)',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (isoDateMatch != null) {
      return _validatedCalendarParts(
        int.tryParse(isoDateMatch.group(1)!),
        int.tryParse(isoDateMatch.group(2)!),
        int.tryParse(isoDateMatch.group(3)!),
      );
    }

    final dmyMatch = RegExp(r'^(\d{1,2})[/\-](\d{1,2})[/\-](\d{4})$')
        .firstMatch(trimmed);
    if (dmyMatch != null) {
      return _validatedCalendarParts(
        int.tryParse(dmyMatch.group(3)!),
        int.tryParse(dmyMatch.group(2)!),
        int.tryParse(dmyMatch.group(1)!),
      );
    }

    final ymdSlash = RegExp(r'^(\d{4})/(\d{1,2})/(\d{1,2})$')
        .firstMatch(trimmed);
    if (ymdSlash != null) {
      return _validatedCalendarParts(
        int.tryParse(ymdSlash.group(1)!),
        int.tryParse(ymdSlash.group(2)!),
        int.tryParse(ymdSlash.group(3)!),
      );
    }

    final parsed = DateTime.tryParse(trimmed);
    if (parsed == null) return null;
    final companyCal =
        parsed.toUtc().add(const Duration(hours: 5, minutes: 30));
    return (
      year: companyCal.year,
      month: companyCal.month,
      day: companyCal.day,
    );
  }

  static String _normalizeDobForModel(dynamic rawDob) {
    if (rawDob == null) return '';
    final str = rawDob.toString().trim();
    if (str.isEmpty) return '';
    final parts = parseCalendarDateParts(str);
    if (parts == null) return str.split('T').first;
    final y = parts.year.toString().padLeft(4, '0');
    final m = parts.month.toString().padLeft(2, '0');
    final d = parts.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'employeeId': employeeId,
      'name': name,
      'email': email,
      'phoneNumber': phoneNumber,
      'department': department,
      'role': role,
      'joinDate': joinDate,
      'status': status,
      'onLeaveToday': onLeaveToday,
      'designation': designation,
      'workMode': workMode,
      'salary': salary,
      'salaryCurrency': salaryCurrency,
      'salaryEffectiveDate': salaryEffectiveDate,
      'paidLeaveAllowance': paidLeaveAllowance,
      'salaryHistory': salaryHistory.map((h) => h.toJson()).toList(),
      'dateOfBirth': dateOfBirth,
      'isDeleted': isDeleted,
      if (deletedAt != null) 'deletedAt': deletedAt,
      'isDeactivated': isDeactivated,
    };
  }

  /// Returns friendly Birthday string (Month & Day only, hiding birth year from general public)
  String get birthdayFormatted {
    if (dateOfBirth.isEmpty) return '';
    final parts = parseCalendarDateParts(dateOfBirth);
    if (parts == null) return dateOfBirth;
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    return '${months[parts.month - 1]} ${parts.day}';
  }

  Staff copyWith({
    String? id,
    String? employeeId,
    String? name,
    String? email,
    String? phoneNumber,
    String? department,
    String? role,
    String? joinDate,
    String? status,
    bool? onLeaveToday,
    String? designation,
    String? workMode,
    double? salary,
    String? salaryCurrency,
    String? salaryEffectiveDate,
    int? paidLeaveAllowance,
    List<SalaryHistoryItem>? salaryHistory,
    String? dateOfBirth,
    bool? isDeleted,
    String? deletedAt,
    bool? isDeactivated,
  }) {
    return Staff(
      id: id ?? this.id,
      employeeId: employeeId ?? this.employeeId,
      name: name ?? this.name,
      email: email ?? this.email,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      department: department ?? this.department,
      role: role ?? this.role,
      joinDate: joinDate ?? this.joinDate,
      status: status ?? this.status,
      onLeaveToday: onLeaveToday ?? this.onLeaveToday,
      designation: designation ?? this.designation,
      workMode: workMode ?? this.workMode,
      salary: salary ?? this.salary,
      salaryCurrency: salaryCurrency ?? this.salaryCurrency,
      salaryEffectiveDate: salaryEffectiveDate ?? this.salaryEffectiveDate,
      paidLeaveAllowance: paidLeaveAllowance ?? this.paidLeaveAllowance,
      salaryHistory: salaryHistory ?? this.salaryHistory,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAt: deletedAt ?? this.deletedAt,
      isDeactivated: isDeactivated ?? this.isDeactivated,
    );
  }
}

class SalaryHistoryItem {
  final double amount;
  final String currency;
  final String effectiveDate;
  final String changedBy;
  final String reason;
  final String timestamp;

  SalaryHistoryItem({
    required this.amount,
    this.currency = 'INR',
    required this.effectiveDate,
    required this.changedBy,
    this.reason = '',
    required this.timestamp,
  });

  factory SalaryHistoryItem.fromJson(Map<String, dynamic> json) {
    return SalaryHistoryItem(
      amount: (json['amount'] is num)
          ? (json['amount'] as num).toDouble()
          : (double.tryParse(json['amount']?.toString() ?? '0') ?? 0.0),
      currency: json['currency'] ?? 'INR',
      effectiveDate: json['effectiveDate'] ?? '',
      changedBy: json['changedBy'] ?? 'HR Admin',
      reason: json['reason'] ?? '',
      timestamp: json['timestamp'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'amount': amount,
      'currency': currency,
      'effectiveDate': effectiveDate,
      'changedBy': changedBy,
      'reason': reason,
      'timestamp': timestamp,
    };
  }
}
