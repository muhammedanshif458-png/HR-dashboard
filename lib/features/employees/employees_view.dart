import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/hr_provider.dart';
import '../../models/staff.dart';
import '../../core/department_helper.dart';
import '../../widgets/header.dart';
import '../../widgets/modals.dart';
import '../../widgets/sidebar.dart';
import '../../utils/date_time_utils.dart';

class EmployeesView extends StatefulWidget {
  const EmployeesView({super.key});

  @override
  State<EmployeesView> createState() => _EmployeesViewState();
}

class _EmployeesViewState extends State<EmployeesView> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final prov = context.read<HRProvider>();
        prov.loadEmployeeDirectory(page: 1);
        if (prov.departments.isEmpty && !prov.isDepartmentsLoading) {
          prov.fetchDepartments();
        }
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hrProvider = context.watch<HRProvider>();
    final employees = hrProvider.filteredEmployeeList;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: const Header(),
      drawer: const AppSidebar(isDrawer: true),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Bar
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'LY SOFTWARE • PEOPLE DIRECTORY',
                        style: TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          color: Color(0xFF64748B),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Employee Directory',
                        style: TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'View staff members, update profiles, and manage employee employment records.',
                        style:
                            TextStyle(fontFamily: 'Plus Jakarta Sans', color: Color(0xFF64748B), fontSize: 13),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                ElevatedButton.icon(
                  onPressed: () => Modals.showAddStaffModal(context),
                  icon: const Icon(Icons.person_add, size: 18),
                  label: const Text('Add Staff Member'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F172A),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 12),
                    textStyle: const TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Search and Filters
            Card(
              elevation: 2.5,
              shadowColor: const Color(0x140F172A),
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              color: const Color(0xFFEEF2FA),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: 14.0, vertical: 12.0),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    // Search
                    SizedBox(
                      width: 220,
                      child: TextField(
                        controller: _searchController,
                        style: const TextStyle(
                            fontFamily: 'Plus Jakarta Sans', fontSize: 13),
                        decoration: InputDecoration(
                          hintText: 'Search by name, email, departme...',
                          hintStyle: const TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              color: Color(0xFF94A3B8),
                              fontSize: 13),
                          prefixIcon: const Icon(Icons.search,
                              size: 18, color: Color(0xFF94A3B8)),
                          filled: true,
                          fillColor: Colors.white,
                          isDense: true,
                          suffixIcon: _searchController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 14),
                                  onPressed: () {
                                    _searchController.clear();
                                    hrProvider.setEmployeeSearchQuery('');
                                  },
                                )
                              : null,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide:
                                const BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide:
                                const BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide:
                                const BorderSide(color: Color(0xFF0F172A)),
                          ),
                        ),
                        onChanged: (val) =>
                            hrProvider.setEmployeeSearchQuery(val),
                      ),
                    ),

                    // Department Filter
                    Builder(builder: (context) {
                      final deptDropdownData =
                          DepartmentHelper.buildFilterDropdown(
                        currentValue: hrProvider.employeeDeptFilter,
                        departments: hrProvider.departments,
                        isLoading: hrProvider.isDepartmentsLoading,
                        error: hrProvider.departmentsError,
                      );
                      return SizedBox(
                        width: 180,
                        child: DropdownButtonFormField<String>(
                          key: ValueKey(
                              'employee_dept_filter_${deptDropdownData.value}'),
                          isExpanded: true,
                          value: deptDropdownData.value,
                          icon: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.keyboard_arrow_down,
                                  size: 14, color: Color(0xFF64748B)),
                              SizedBox(width: 1),
                              Icon(Icons.keyboard_arrow_down,
                                  size: 14, color: Color(0xFF64748B)),
                            ],
                          ),
                          style: const TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF0F172A)),
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: Colors.white,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            labelText: 'Department',
                            floatingLabelBehavior: FloatingLabelBehavior.always,
                            labelStyle: const TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              color: Color(0xFF64748B),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                            floatingLabelStyle: const TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              color: Color(0xFF64748B),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(
                                  color: Color(0xFFE2E8F0)),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(
                                  color: Color(0xFFE2E8F0)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(
                                  color: Color(0xFF0F172A)),
                            ),
                            suffixIcon: hrProvider.isDepartmentsLoading
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: Padding(
                                      padding: EdgeInsets.all(12),
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2),
                                    ),
                                  )
                                : null,
                          ),
                          items: deptDropdownData.items,
                          onChanged: (val) {
                            if (val != null) {
                              hrProvider.setEmployeeDeptFilter(val);
                            }
                          },
                        ),
                      );
                    }),

                    // Status Filter
                    SizedBox(
                      width: 165,
                      child: DropdownButtonFormField<String>(
                        key: ValueKey(
                            'employee_status_filter_${hrProvider.employeeStatusFilter}'),
                        isExpanded: true,
                        value: const [
                          'all',
                          'active',
                          'inactive',
                          'on_leave',
                          'resigned'
                        ].contains(hrProvider.employeeStatusFilter)
                            ? hrProvider.employeeStatusFilter
                            : 'all',
                        icon: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.keyboard_arrow_down,
                                size: 14, color: Color(0xFF64748B)),
                            SizedBox(width: 1),
                            Icon(Icons.keyboard_arrow_down,
                                size: 14, color: Color(0xFF64748B)),
                          ],
                        ),
                        style: const TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF0F172A)),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: Colors.white,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                          labelText: 'Status',
                          floatingLabelBehavior: FloatingLabelBehavior.always,
                          labelStyle: const TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            color: Color(0xFF64748B),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                          floatingLabelStyle: const TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            color: Color(0xFF64748B),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide:
                                const BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide:
                                const BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide:
                                const BorderSide(color: Color(0xFF0F172A)),
                          ),
                        ),
                        items: const [
                          DropdownMenuItem(
                              value: 'all', child: Text('All Statuses')),
                          DropdownMenuItem(
                              value: 'active', child: Text('Active')),
                          DropdownMenuItem(
                              value: 'inactive', child: Text('Inactive')),
                          DropdownMenuItem(
                              value: 'on_leave', child: Text('On Leave')),
                          DropdownMenuItem(
                              value: 'resigned', child: Text('Resigned')),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            hrProvider.setEmployeeStatusFilter(val);
                          }
                        },
                      ),
                    ),

                    SizedBox(
                      width: 175,
                      child: DropdownButtonFormField<String>(
                        key: ValueKey(
                            'employee_work_mode_filter_${hrProvider.employeeWorkModeFilter}'),
                        isExpanded: true,
                        initialValue: const ['all', 'Office', 'WFH']
                                .contains(hrProvider.employeeWorkModeFilter)
                            ? hrProvider.employeeWorkModeFilter
                            : 'all',
                        icon: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.keyboard_arrow_down,
                                size: 14, color: Color(0xFF64748B)),
                            SizedBox(width: 1),
                            Icon(Icons.keyboard_arrow_down,
                                size: 14, color: Color(0xFF64748B)),
                          ],
                        ),
                        style: const TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF0F172A)),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: Colors.white,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                          labelText: 'Work Mode',
                          floatingLabelBehavior: FloatingLabelBehavior.always,
                          labelStyle: const TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            color: Color(0xFF64748B),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                          floatingLabelStyle: const TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            color: Color(0xFF64748B),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide:
                                const BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide:
                                const BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide:
                                const BorderSide(color: Color(0xFF0F172A)),
                          ),
                        ),
                        items: const [
                          DropdownMenuItem(
                              value: 'all', child: Text('All Work Modes')),
                          DropdownMenuItem(
                              value: 'Office', child: Text('Work From Office')),
                          DropdownMenuItem(
                              value: 'WFH', child: Text('Work From Home')),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            hrProvider.setEmployeeWorkModeFilter(val);
                          }
                        },
                      ),
                    ),

                    // Reset Filters
                    if (hrProvider.employeeSearchQuery.isNotEmpty ||
                        hrProvider.employeeDeptFilter != 'all' ||
                        hrProvider.employeeStatusFilter != 'all' ||
                        hrProvider.employeeWorkModeFilter != 'all')
                      TextButton.icon(
                        onPressed: () {
                          _searchController.clear();
                          hrProvider.setEmployeeSearchQuery('');
                          hrProvider.setEmployeeDeptFilter('all');
                          hrProvider.setEmployeeStatusFilter('all');
                          hrProvider.setEmployeeWorkModeFilter('all');
                        },
                        icon: const Icon(Icons.filter_alt_off, size: 16),
                        label: const Text('Reset'),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            if (hrProvider.apiStaffError.isNotEmpty && employees.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: MaterialBanner(
                  content: Text(
                      'Could not refresh the directory: ${hrProvider.apiStaffError}'),
                  leading: const Icon(Icons.cloud_off_outlined),
                  actions: [
                    TextButton(
                      onPressed: () => hrProvider.loadEmployeeDirectory(),
                      child: const Text('Retry'),
                    )
                  ],
                ),
              ),

            // Employee Directory Table
            Card(
              elevation: 2.5,
              shadowColor: const Color(0x140F172A),
              surfaceTintColor: Colors.transparent,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              color: Colors.white,
              child: hrProvider.isApiStaffLoading && employees.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(48),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  : hrProvider.apiStaffError.isNotEmpty && employees.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.all(32),
                          child: Column(children: [
                            Text(hrProvider.apiStaffError,
                                style: const TextStyle(
                                    fontFamily: 'Plus Jakarta Sans',
                                    color: Colors.red)),
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              onPressed: () =>
                                  hrProvider.loadEmployeeDirectory(),
                              icon: const Icon(Icons.refresh),
                              label: const Text('Retry'),
                            ),
                          ]),
                        )
                      : employees.isEmpty
                          ? Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(48.0),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.person_search,
                                      size: 54, color: Colors.grey.shade400),
                                  const SizedBox(height: 12),
                                  const Text(
                                    'No employees match criteria',
                                    style: TextStyle(
                                        fontFamily: 'Plus Jakarta Sans',
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF334155)),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                      'Try broadening your search or clear filters.',
                                      style: TextStyle(
                                          fontFamily: 'Plus Jakarta Sans',
                                          color: Colors.grey.shade600,
                                          fontSize: 13)),
                                ],
                              ),
                            )
                          : SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: DataTable(
                                horizontalMargin: 20,
                                columnSpacing: 20,
                                headingRowHeight: 44,
                                dataRowMinHeight: 52,
                                dataRowMaxHeight: 58,
                                headingRowColor: WidgetStateProperty.all(
                                    const Color(0xFFFAFAFA)),
                                columns: const [
                                  DataColumn(
                                      label: Text('EMPLOYEE NAME',
                                          style: TextStyle(
                                              fontFamily: 'Plus Jakarta Sans',
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 0.8,
                                              color: Color(0xFF64748B)))),
                                  DataColumn(
                                      label: Text('DEPARTMENT',
                                          style: TextStyle(
                                              fontFamily: 'Plus Jakarta Sans',
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 0.8,
                                              color: Color(0xFF64748B)))),
                                  DataColumn(
                                      label: Text('DESIGNATION',
                                          style: TextStyle(
                                              fontFamily: 'Plus Jakarta Sans',
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 0.8,
                                              color: Color(0xFF64748B)))),
                                  DataColumn(
                                      label: Text('PHONE NUMBER',
                                          style: TextStyle(
                                              fontFamily: 'Plus Jakarta Sans',
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 0.8,
                                              color: Color(0xFF64748B)))),
                                  DataColumn(
                                      label: Text('MONTHLY SALARY',
                                          style: TextStyle(
                                              fontFamily: 'Plus Jakarta Sans',
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 0.8,
                                              color: Color(0xFF64748B)))),
                                  DataColumn(
                                      label: Text('JOINING DATE',
                                          style: TextStyle(
                                              fontFamily: 'Plus Jakarta Sans',
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 0.8,
                                              color: Color(0xFF64748B)))),
                                  DataColumn(
                                      label: Text('STATUS',
                                          style: TextStyle(
                                              fontFamily: 'Plus Jakarta Sans',
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 0.8,
                                              color: Color(0xFF64748B)))),
                                  DataColumn(
                                      label: Text('WORK MODE',
                                          style: TextStyle(
                                              fontFamily: 'Plus Jakarta Sans',
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 0.8,
                                              color: Color(0xFF64748B)))),
                                  DataColumn(
                                      label: Text('ACTIONS',
                                          style: TextStyle(
                                              fontFamily: 'Plus Jakarta Sans',
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 0.8,
                                              color: Color(0xFF64748B)))),
                                ],
                                rows: employees.map((staff) {
                                  return _buildEmployeeRow(
                                      context, staff, hrProvider);
                                }).toList(),
                              ),
                            ),
            ),
            if (hrProvider.employeeTotalPages > 0 || employees.isNotEmpty) ...[
              const SizedBox(height: 16),
              Builder(builder: (context) {
                final int totalCount = hrProvider.employeeTotal > 0
                    ? hrProvider.employeeTotal
                    : employees.length;
                final int start = employees.isEmpty
                    ? 0
                    : ((hrProvider.employeePage - 1) * 20 + 1);
                final int end = employees.isEmpty
                    ? 0
                    : (start + employees.length - 1).clamp(start, totalCount);

                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    RichText(
                      text: TextSpan(
                        style: const TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            fontSize: 13, color: Color(0xFF64748B)),
                        children: [
                          const TextSpan(text: 'Showing '),
                          TextSpan(
                            text: '$start',
                            style: const TextStyle(
                                fontFamily: 'Plus Jakarta Sans',
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0F172A)),
                          ),
                          const TextSpan(text: ' to '),
                          TextSpan(
                            text: '$end',
                            style: const TextStyle(
                                fontFamily: 'Plus Jakarta Sans',
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0F172A)),
                          ),
                          const TextSpan(text: ' of '),
                          TextSpan(
                            text: '$totalCount',
                            style: const TextStyle(
                                fontFamily: 'Plus Jakarta Sans',
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0F172A)),
                          ),
                          const TextSpan(text: ' staff members'),
                        ],
                      ),
                    ),
                    Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: IconButton(
                            padding: EdgeInsets.zero,
                            tooltip: 'Previous page',
                            onPressed: hrProvider.employeePage > 1 &&
                                    !hrProvider.isApiStaffLoading
                                ? () => hrProvider
                                    .setEmployeePage(hrProvider.employeePage - 1)
                                : null,
                            icon: const Icon(Icons.chevron_left,
                                size: 18, color: Color(0xFF64748B)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0F172A),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${hrProvider.employeePage}',
                            style: const TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: IconButton(
                            padding: EdgeInsets.zero,
                            tooltip: 'Next page',
                            onPressed: hrProvider.employeePage <
                                        hrProvider.employeeTotalPages &&
                                    !hrProvider.isApiStaffLoading
                                ? () => hrProvider
                                    .setEmployeePage(hrProvider.employeePage + 1)
                                : null,
                            icon: const Icon(Icons.chevron_right,
                                size: 18, color: Color(0xFF64748B)),
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              }),
            ],
          ],
        ),
      ),
    );
  }

  DataRow _buildEmployeeRow(
      BuildContext context, Staff staff, HRProvider hrProvider) {
    final String statusText;
    final Color statusColor;

    if (staff.status == 'resigned') {
      statusText = 'Resigned';
      statusColor = const Color(0xFFEF4444); // Red
    } else if (staff.status == 'inactive') {
      statusText = 'Inactive';
      statusColor = const Color(0xFFF59E0B); // Amber / Orange
    } else if (staff.status == 'terminated') {
      statusText = 'Terminated';
      statusColor = const Color(0xFF64748B); // Slate / Gray
    } else if (staff.status == 'on_leave' || staff.onLeaveToday) {
      statusText = 'On Leave';
      statusColor = const Color(0xFF8B5CF6); // Purple
    } else {
      statusText = 'Active';
      statusColor = const Color(0xFF10B981); // Green
    }

    return DataRow(
      cells: [
        // Name & Email
        DataCell(
          InkWell(
            onTap: () => hrProvider.viewStaffProfile(staff.id),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: const Color(0xFFF1F5F9),
                  child: Text(
                    staff.name.isNotEmpty ? staff.name[0] : 'U',
                    style: const TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A)),
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(staff.name,
                        style: const TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                            color: Color(0xFF0F172A))),
                    const SizedBox(height: 1),
                    Text(staff.email,
                        style: const TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            fontSize: 10.5, color: Color(0xFF94A3B8))),
                  ],
                ),
              ],
            ),
          ),
        ),

        // Department
        DataCell(
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: staff.department == 'Tech'
                  ? const Color(0xFFF1F5F9)
                  : staff.department == 'Telecalling'
                      ? const Color(0xFFFEE2E2)
                      : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              staff.department,
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                color: staff.department == 'Tech'
                    ? const Color(0xFF475569)
                    : staff.department == 'Telecalling'
                        ? const Color(0xFFEF4444)
                        : const Color(0xFF475569),
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),

        // Designation
        DataCell(Text(
            staff.designation.isNotEmpty ? staff.designation : staff.role,
            style: const TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 12.5,
                color: Color(0xFF334155)))),

        // Phone Number
        DataCell(Text(staff.phoneNumber.isNotEmpty ? staff.phoneNumber : '—',
            style: const TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 12.5,
                color: Color(0xFF334155)))),

        // Monthly Salary
        DataCell(
          InkWell(
            onTap: () => Modals.showSalaryHistoryModal(context, staff),
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${staff.salaryCurrency} ${staff.salary > 0 ? staff.salary.toStringAsFixed(0) : '0'}',
                    style: const TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.access_time,
                      size: 13, color: Color(0xFF94A3B8)),
                ],
              ),
            ),
          ),
        ),

        // Joining Date
        DataCell(Text(formatEmployeeJoiningDate(staff.joinDate),
            style: const TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 12.5,
                color: Color(0xFF334155)))),

        // Status Badge
        DataCell(
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              statusText,
              style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  color: statusColor,
                  fontSize: 11,
                  fontWeight: FontWeight.bold),
            ),
          ),
        ),

        // Work Mode
        DataCell(
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: staff.workMode == 'WFH'
                  ? const Color(0xFFF3E8FF)
                  : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              staff.workMode,
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: staff.workMode == 'WFH'
                    ? const Color(0xFF7E22CE)
                    : const Color(0xFF475569),
              ),
            ),
          ),
        ),

        // Actions
        DataCell(
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.account_circle_outlined,
                    size: 18, color: Color(0xFF2563EB)),
                tooltip: 'View Profile',
                onPressed: () => hrProvider.viewStaffProfile(staff.id),
              ),
              IconButton(
                icon: const Icon(Icons.edit_outlined,
                    size: 18, color: Color(0xFF475569)),
                tooltip: 'Edit Details',
                onPressed: () => Modals.showEditStaffModal(context, staff),
              ),
              IconButton(
                icon: const Icon(Icons.currency_rupee,
                    size: 18, color: Color(0xFF10B981)),
                tooltip: 'Edit Salary',
                onPressed: () => Modals.showEditSalaryModal(context, staff),
              ),
              if (staff.status == 'active')
                IconButton(
                  icon: const Icon(Icons.person_off_outlined,
                      size: 18, color: Color(0xFFF59E0B)),
                  tooltip: 'Deactivate Employee',
                  onPressed: () =>
                      _showDeactivateConfirm(context, staff, hrProvider),
                ),
              if (staff.status == 'inactive')
                IconButton(
                  icon: const Icon(Icons.how_to_reg_outlined,
                      size: 18, color: Color(0xFF10B981)),
                  tooltip: 'Reactivate Employee',
                  onPressed: () =>
                      _showReactivateConfirm(context, staff, hrProvider),
                ),
              if (hrProvider.isHRAdmin)
                IconButton(
                  icon: const Icon(Icons.delete_outline,
                      size: 18, color: Color(0xFFDC2626)),
                  tooltip: 'Delete Employee',
                  onPressed: () =>
                      _showDeleteConfirm(context, staff, hrProvider),
                ),
            ],
          ),
        ),
      ],
    );
  }

  void _showDeactivateConfirm(
      BuildContext context, Staff staff, HRProvider hrProvider) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Color(0xFFF59E0B)),
            SizedBox(width: 8),
            Text('Deactivate Employee'),
          ],
        ),
        content: Text(
          'Are you sure you want to deactivate ${staff.name}? The employee will no longer be able to log in, but their historical records will be preserved.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFF59E0B),
                foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.pop(ctx);
              final success = await hrProvider.deactivateStaff(staff.id);
              if (context.mounted) {
                if (success) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('${staff.name} has been deactivated.'),
                      backgroundColor: const Color(0xFFF59E0B),
                    ),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(hrProvider.apiStaffError.isNotEmpty
                        ? hrProvider.apiStaffError
                        : 'Could not deactivate employee.'),
                  ));
                }
              }
            },
            child: const Text('Deactivate'),
          ),
        ],
      ),
    );
  }

  void _showReactivateConfirm(
      BuildContext context, Staff staff, HRProvider hrProvider) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.check_circle_outline, color: Color(0xFF10B981)),
            SizedBox(width: 8),
            Text('Reactivate Employee'),
          ],
        ),
        content: Text(
          'Are you sure you want to reactivate ${staff.name}? The employee account will be restored to active status and login access will be re-enabled.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
                foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.pop(ctx);
              final success = await hrProvider.reactivateStaff(staff.id);
              if (context.mounted) {
                if (success) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('${staff.name} has been reactivated.'),
                      backgroundColor: const Color(0xFF10B981),
                    ),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(hrProvider.apiStaffError.isNotEmpty
                        ? hrProvider.apiStaffError
                        : 'Could not reactivate employee.'),
                  ));
                }
              }
            },
            child: const Text('Reactivate'),
          ),
        ],
      ),
    );
  }

  void _showDeleteConfirm(
      BuildContext context, Staff staff, HRProvider hrProvider) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.delete_forever_outlined, color: Colors.red),
            SizedBox(width: 8),
            Text('Delete Employee'),
          ],
        ),
        content: Text(
          'Are you sure you want to delete ${staff.name}? This will remove the employee record from the directory while preserving their historical records.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.pop(ctx);
              final success = await hrProvider.deleteEmployee(staff.id);
              if (context.mounted) {
                if (success) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('${staff.name} has been deleted.'),
                      backgroundColor: Colors.red,
                    ),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(hrProvider.apiStaffError.isNotEmpty
                        ? hrProvider.apiStaffError
                        : 'Could not delete employee.'),
                  ));
                }
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}
