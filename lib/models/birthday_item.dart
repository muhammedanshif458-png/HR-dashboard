import 'staff.dart';

class BirthdayItem {
  final String id;
  final String employeeId;
  final String name;
  final String department;
  final String designation;
  final String? profileImage;
  final String birthdayFormatted;
  final int birthdayMonth;
  final int birthdayDay;
  final int daysUntil;
  final bool isToday;

  BirthdayItem({
    required this.id,
    required this.employeeId,
    required this.name,
    required this.department,
    this.designation = '',
    this.profileImage,
    required this.birthdayFormatted,
    required this.birthdayMonth,
    required this.birthdayDay,
    this.daysUntil = 0,
    this.isToday = false,
  });

  factory BirthdayItem.fromJson(Map<String, dynamic> json) {
    final first = (json['firstName'] ?? '').toString().trim();
    final last = (json['lastName'] ?? '').toString().trim();
    final rawName = (json['name'] ?? '').toString().trim();
    final resolvedName = rawName.isNotEmpty
        ? rawName
        : (first.isNotEmpty || last.isNotEmpty
            ? '$first $last'.trim()
            : (json['employeeId']?.toString() ?? ''));

    final rawDob = json['dateOfBirth'] ?? json['dob'];
    final dobParts = rawDob != null
        ? Staff.parseCalendarDateParts(rawDob.toString())
        : null;

    final month = (json['birthdayMonth'] is num)
        ? (json['birthdayMonth'] as num).toInt()
        : (int.tryParse(json['birthdayMonth']?.toString() ?? '') ??
            dobParts?.month ??
            1);
    final day = (json['birthdayDay'] is num)
        ? (json['birthdayDay'] as num).toInt()
        : (int.tryParse(json['birthdayDay']?.toString() ?? '') ??
            dobParts?.day ??
            1);

    const monthNames = [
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
      'Dec',
    ];
    final rawFormatted = json['birthdayFormatted']?.toString().trim() ?? '';
    final hasCalendarSource = json['birthdayMonth'] != null || dobParts != null;
    final formatted = rawFormatted.isNotEmpty
        ? rawFormatted
        : (hasCalendarSource && month >= 1 && month <= 12
            ? '${monthNames[month - 1]} $day'
            : '');

    return BirthdayItem(
      id: json['id']?.toString() ?? json['_id']?.toString() ?? '',
      employeeId: json['employeeId']?.toString() ?? '',
      name: resolvedName,
      department: json['department']?.toString() ?? 'Unassigned',
      designation: json['designation']?.toString() ?? '',
      profileImage: json['profileImage']?.toString(),
      birthdayFormatted: formatted,
      birthdayMonth: month,
      birthdayDay: day,
      daysUntil: (json['daysUntil'] is num)
          ? (json['daysUntil'] as num).toInt()
          : (int.tryParse(json['daysUntil']?.toString() ?? '0') ?? 0),
      isToday: json['isToday'] == true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'employeeId': employeeId,
      'name': name,
      'department': department,
      'designation': designation,
      'profileImage': profileImage,
      'birthdayFormatted': birthdayFormatted,
      'birthdayMonth': birthdayMonth,
      'birthdayDay': birthdayDay,
      'daysUntil': daysUntil,
      'isToday': isToday,
    };
  }
}
