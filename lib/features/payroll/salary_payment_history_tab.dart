import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/hr_models.dart';
import '../../providers/hr_provider.dart';

class SalaryPaymentHistoryTab extends StatefulWidget {
  const SalaryPaymentHistoryTab({super.key});

  @override
  State<SalaryPaymentHistoryTab> createState() =>
      _SalaryPaymentHistoryTabState();
}

class _SalaryPaymentHistoryTabState extends State<SalaryPaymentHistoryTab> {
  static const _fontFamily = 'Plus Jakarta Sans';

  static const _departmentOptions = <String>[
    'all',
    'Tech',
    'Telecalling',
    'Management',
  ];

  static const _months = <String>[
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static const _dropdownTextStyle = TextStyle(
    fontFamily: _fontFamily,
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: Color(0xFF0F172A),
  );

  static const _columnHeadingStyle = TextStyle(
    fontFamily: _fontFamily,
    fontSize: 11.5,
    fontWeight: FontWeight.w700,
    color: Color(0xFF64748B),
    letterSpacing: 0.4,
  );

  static const _cellTextStyle = TextStyle(
    fontFamily: _fontFamily,
    fontSize: 13,
    fontWeight: FontWeight.w500,
    color: Color(0xFF334155),
  );

  late final TextEditingController _searchController;
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    final provider = context.read<HRProvider>();
    _searchController =
        TextEditingController(text: provider.salaryPaymentSearchQuery);
    if (!_departmentOptions.contains(provider.salaryPaymentDepartment)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final current = context.read<HRProvider>();
        if (!_departmentOptions.contains(current.salaryPaymentDepartment)) {
          current.setSalaryPaymentDepartment('all', historyOnly: true);
        }
      });
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _showDetails(
      BuildContext context, HRProvider provider, SalaryPayment payment) async {
    unawaited(provider.loadSalaryPaymentDetails(payment.id));
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Consumer<HRProvider>(
        builder: (context, current, _) {
          final detail = current.selectedSalaryPayment?.id == payment.id
              ? current.selectedSalaryPayment
              : null;
          return AlertDialog(
            backgroundColor: Colors.white,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            titlePadding: const EdgeInsets.fromLTRB(24, 22, 24, 0),
            contentPadding: const EdgeInsets.fromLTRB(24, 16, 24, 12),
            actionsPadding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
            title: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.receipt_long_outlined,
                    color: Color(0xFF15803D),
                    size: 19,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Payment Details',
                    style: TextStyle(
                      fontFamily: _fontFamily,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 460,
              child: current.isSalaryPaymentDetailLoading
                  ? const SizedBox(
                      height: 110,
                      child: Center(
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    )
                  : current.salaryPaymentDetailError != null
                      ? Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFFECACA)),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                current.salaryPaymentDetailError!,
                                style: const TextStyle(
                                  fontFamily: _fontFamily,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF991B1B),
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextButton(
                                onPressed: () => current
                                    .loadSalaryPaymentDetails(payment.id),
                                style: TextButton.styleFrom(
                                  foregroundColor: const Color(0xFF991B1B),
                                  textStyle: const TextStyle(
                                    fontFamily: _fontFamily,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        )
                      : detail == null
                          ? const Text(
                              'Payment details are unavailable.',
                              style: TextStyle(
                                fontFamily: _fontFamily,
                                fontSize: 13,
                                color: Color(0xFF64748B),
                              ),
                            )
                          : _detailsContent(detail),
            ),
            actions: [
              OutlinedButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF0F172A),
                  side: const BorderSide(color: Color(0xFFE2E8F0)),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  textStyle: const TextStyle(
                    fontFamily: _fontFamily,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: const Text('Close'),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _detailsContent(SalaryPayment payment) {
    final employee =
        payment.employeeName.trim().isEmpty ? '—' : payment.employeeName;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _detailRow('Employee', employee),
            _detailRow('Employee ID', _shown(payment.employeeId)),
            _detailRow('Department', _shown(payment.department)),
            _detailRow('Payroll month',
                _period(payment.payrollMonth, payment.payrollYear)),
            _detailRow('Net salary', _money(payment.netSalary)),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 6),
              child: Divider(height: 1, color: Color(0xFFE2E8F0)),
            ),
            _detailRow('Payment date', _date(payment.paymentDate)),
            _detailRow('Payment method', _method(payment.paymentMethod)),
            _detailRow(
                'Transaction reference', _shown(payment.transactionReference)),
            _detailRow('Remarks', _shown(payment.remarks)),
            _detailRow('Confirmed by', _confirmedBy(payment.confirmedBy)),
            _detailRow('Confirmed timestamp', _dateTime(payment.confirmedAt)),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 155,
              child: Text(
                label,
                style: const TextStyle(
                  fontFamily: _fontFamily,
                  color: Color(0xFF64748B),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Expanded(
              child: Text(
                value,
                style: const TextStyle(
                  fontFamily: _fontFamily,
                  color: Color(0xFF0F172A),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<HRProvider>();
    final selectedDepartment =
        _departmentOptions.contains(provider.salaryPaymentDepartment)
            ? provider.salaryPaymentDepartment
            : 'all';
    final year = provider.salaryPaymentYear;
    final years = <int>{
      for (var item = DateTime.now().year - 5;
          item <= DateTime.now().year + 1;
          item++)
        item,
      year,
    }.toList()
      ..sort();
    final searching = provider.salaryPaymentSearchQuery.trim().isNotEmpty;

    return LayoutBuilder(builder: (context, constraints) {
      final isCompact = constraints.maxWidth < 640;
      final horizontalPad = isCompact ? 16.0 : 28.0;
      final contentWidth =
          (constraints.maxWidth - (horizontalPad * 2)).clamp(240.0, 2400.0);
      final totalDisplayCount = provider.salaryPaymentHistoryTotal == 0
          ? provider.salaryPaymentHistory.length
          : provider.salaryPaymentHistoryTotal;

      return SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: horizontalPad,
          vertical: 16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header & Filters Card ──
            _buildHeaderAndFiltersCard(
              provider: provider,
              year: year,
              years: years,
              selectedDepartment: selectedDepartment,
              contentWidth: contentWidth,
            ),
            const SizedBox(height: 20),

            // ── Error Banner ──
            if (provider.salaryPaymentHistoryError != null)
              _errorBanner(provider.salaryPaymentHistoryError!,
                  () => provider.loadSalaryPaymentHistory(page: 1)),

            // ── Main Payment History Card ──
            if (provider.salaryPaymentHistoryError == null ||
                provider.salaryPaymentHistory.isNotEmpty)
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 16),
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 12,
                        runSpacing: 8,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'Payment History Log',
                                style: TextStyle(
                                  fontFamily: _fontFamily,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 3),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEEF2FF),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  '$totalDisplayCount records',
                                  style: const TextStyle(
                                    fontFamily: _fontFamily,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF4F46E5),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (provider.isSalaryPaymentHistoryLoading &&
                        provider.salaryPaymentHistory.isNotEmpty)
                      const LinearProgressIndicator(
                        minHeight: 2,
                        color: Color(0xFF2457D6),
                        backgroundColor: Color(0xFFEFF6FF),
                      )
                    else
                      const Divider(
                          height: 1, thickness: 1, color: Color(0xFFF1F5F9)),
                    if (provider.isSalaryPaymentHistoryLoading &&
                        provider.salaryPaymentHistory.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(48),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 30,
                                height: 30,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              SizedBox(height: 14),
                              Text(
                                'Loading payment history...',
                                style: TextStyle(
                                  fontFamily: _fontFamily,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    else if (provider.salaryPaymentHistory.isEmpty)
                      _emptyState(searching)
                    else
                      _historyTable(provider),
                  ],
                ),
              ),
            const SizedBox(height: 24),
          ],
        ),
      );
    });
  }

  Widget _buildHeaderAndFiltersCard({
    required HRProvider provider,
    required int year,
    required List<int> years,
    required String selectedDepartment,
    required double contentWidth,
  }) {
    final fieldMaxWidth = (contentWidth - 40).clamp(160.0, 260.0);
    double fieldWidth(double target) =>
        target > fieldMaxWidth ? fieldMaxWidth : target;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFEEF2FF),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.history_outlined,
                  color: Color(0xFF4F46E5),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Payment History',
                      style: TextStyle(
                        fontFamily: _fontFamily,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Review employee salary payments and confirmations.',
                      style: TextStyle(
                        fontFamily: _fontFamily,
                        fontSize: 12.5,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: IconButton(
                  key: const ValueKey('salary_payment_history_refresh'),
                  tooltip: 'Refresh Payment History',
                  onPressed: provider.isSalaryPaymentHistoryLoading
                      ? null
                      : () => provider.loadSalaryPaymentHistory(page: 1),
                  icon: provider.isSalaryPaymentHistoryLoading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFF0F172A),
                          ),
                        )
                      : const Icon(
                          Icons.refresh_rounded,
                          color: Color(0xFF0F172A),
                          size: 19,
                        ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: fieldWidth(155),
                child: DropdownButtonFormField<int>(
                  key: ValueKey(
                      'payment_history_month_${provider.salaryPaymentMonth}'),
                  initialValue: provider.salaryPaymentMonth,
                  isExpanded: true,
                  style: _dropdownTextStyle,
                  icon: const Icon(Icons.keyboard_arrow_down_rounded,
                      size: 18, color: Color(0xFF64748B)),
                  decoration: _filterDecoration('Month'),
                  items: List.generate(12, (i) => i + 1)
                      .map((month) => DropdownMenuItem(
                            value: month,
                            child: Text(_months[month - 1],
                                style: _dropdownTextStyle),
                          ))
                      .toList(),
                  onChanged: (month) {
                    if (month != null) {
                      provider.setSalaryPaymentMonth(month, year,
                          historyOnly: true);
                    }
                  },
                ),
              ),
              SizedBox(
                width: fieldWidth(120),
                child: DropdownButtonFormField<int>(
                  key: ValueKey('payment_history_year_$year'),
                  initialValue: year,
                  isExpanded: true,
                  style: _dropdownTextStyle,
                  icon: const Icon(Icons.keyboard_arrow_down_rounded,
                      size: 18, color: Color(0xFF64748B)),
                  decoration: _filterDecoration('Year'),
                  items: years
                      .map((item) => DropdownMenuItem(
                            value: item,
                            child: Text('$item', style: _dropdownTextStyle),
                          ))
                      .toList(),
                  onChanged: (selectedYear) {
                    if (selectedYear != null) {
                      provider.setSalaryPaymentMonth(
                          provider.salaryPaymentMonth, selectedYear,
                          historyOnly: true);
                    }
                  },
                ),
              ),
              SizedBox(
                width: fieldWidth(205),
                child: DropdownButtonFormField<String>(
                  key: ValueKey(
                      'payment_history_department_$selectedDepartment'),
                  initialValue: selectedDepartment,
                  isExpanded: true,
                  style: _dropdownTextStyle,
                  icon: const Icon(Icons.keyboard_arrow_down_rounded,
                      size: 18, color: Color(0xFF64748B)),
                  decoration: _filterDecoration('Department'),
                  items: _departmentOptions
                      .map((department) => DropdownMenuItem(
                            value: department,
                            child: Text(
                              department == 'all'
                                  ? 'All Departments'
                                  : department,
                              style: _dropdownTextStyle,
                            ),
                          ))
                      .toList(),
                  onChanged: (department) {
                    if (department != null) {
                      provider.setSalaryPaymentDepartment(department,
                          historyOnly: true);
                    }
                  },
                ),
              ),
              SizedBox(
                width: fieldWidth(165),
                child: DropdownButtonFormField<String>(
                  key: ValueKey(
                      'payment_history_status_${provider.salaryPaymentStatusFilter}'),
                  initialValue:
                      provider.salaryPaymentStatusFilter.toLowerCase() == 'all'
                          ? 'all'
                          : provider.salaryPaymentStatusFilter,
                  isExpanded: true,
                  style: _dropdownTextStyle,
                  icon: const Icon(Icons.keyboard_arrow_down_rounded,
                      size: 18, color: Color(0xFF64748B)),
                  decoration: _filterDecoration('Payment Status'),
                  items: const [
                    DropdownMenuItem(
                        value: 'all',
                        child: Text('All', style: _dropdownTextStyle)),
                    DropdownMenuItem(
                        value: 'PAID',
                        child: Text('PAID', style: _dropdownTextStyle)),
                    DropdownMenuItem(
                        value: 'PENDING',
                        child: Text('PENDING', style: _dropdownTextStyle)),
                  ],
                  onChanged: (status) {
                    if (status != null) {
                      provider.setSalaryPaymentStatus(status,
                          historyOnly: true);
                    }
                  },
                ),
              ),
              SizedBox(
                width: fieldWidth(255),
                child: TextField(
                  key: const ValueKey('payment_history_search'),
                  controller: _searchController,
                  style: _dropdownTextStyle,
                  decoration: _filterDecoration(
                    'Employee search',
                    hintText: 'Name or employee ID',
                    prefixIcon: const Icon(Icons.search_rounded,
                        size: 18, color: Color(0xFF94A3B8)),
                    suffixIcon: _searchController.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear employee search',
                            onPressed: () {
                              _searchDebounce?.cancel();
                              _searchController.clear();
                              provider.setSalaryPaymentSearch('',
                                  historyOnly: true);
                              setState(() {});
                            },
                            icon: const Icon(Icons.close_rounded,
                                size: 17, color: Color(0xFF64748B)),
                          ),
                  ),
                  onChanged: (value) {
                    setState(() {});
                    _searchDebounce?.cancel();
                    _searchDebounce = Timer(
                        const Duration(milliseconds: 350),
                        () => provider.setSalaryPaymentSearch(value,
                            historyOnly: true));
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  InputDecoration _filterDecoration(
    String label, {
    String? hintText,
    Widget? prefixIcon,
    Widget? suffixIcon,
  }) =>
      InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(
          fontFamily: _fontFamily,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: Color(0xFF64748B),
        ),
        hintText: hintText,
        hintStyle: const TextStyle(
          fontFamily: _fontFamily,
          fontSize: 12.5,
          color: Color(0xFF94A3B8),
        ),
        prefixIcon: prefixIcon,
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFF2457D6), width: 1.5),
        ),
      );

  Widget _historyTable(HRProvider provider) {
    final rows = provider.salaryPaymentHistory;
    final totalRecords = provider.salaryPaymentHistoryTotal == 0
        ? rows.length
        : provider.salaryPaymentHistoryTotal;
    final totalPages = provider.salaryPaymentHistoryTotalPages > 0
        ? provider.salaryPaymentHistoryTotalPages
        : 1;
    final canPrev = provider.salaryPaymentHistoryPage > 1 &&
        !provider.isSalaryPaymentHistoryLoading;
    final canNext =
        provider.salaryPaymentHistoryPage < provider.salaryPaymentHistoryTotalPages &&
            !provider.isSalaryPaymentHistoryLoading;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            horizontalMargin: 20,
            columnSpacing: 22,
            headingRowHeight: 46,
            dataRowMinHeight: 58,
            dataRowMaxHeight: 66,
            headingRowColor: WidgetStateProperty.all(const Color(0xFFFAFAFA)),
            columns: const [
              DataColumn(label: Text('Employee ID', style: _columnHeadingStyle)),
              DataColumn(
                  label: Text('Employee Name', style: _columnHeadingStyle)),
              DataColumn(label: Text('Department', style: _columnHeadingStyle)),
              DataColumn(
                  label: Text('Payroll Month', style: _columnHeadingStyle)),
              DataColumn(label: Text('Net Salary', style: _columnHeadingStyle)),
              DataColumn(
                  label: Text('Payment Status', style: _columnHeadingStyle)),
              DataColumn(
                  label: Text('Payment Date', style: _columnHeadingStyle)),
              DataColumn(
                  label: Text('Payment Method', style: _columnHeadingStyle)),
              DataColumn(
                  label:
                      Text('Transaction Reference', style: _columnHeadingStyle)),
              DataColumn(
                  label: Text('Confirmed By', style: _columnHeadingStyle)),
              DataColumn(label: Text('Action', style: _columnHeadingStyle)),
            ],
            rows: rows.map((payment) {
              final paid = payment.status.toUpperCase() == 'PAID';
              final empName = _shown(payment.employeeName);
              final initials = _initialsFor(payment.employeeName);
              final refText = _shown(payment.transactionReference);
              return DataRow(
                cells: [
                  DataCell(
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        _shown(payment.employeeId),
                        style: const TextStyle(
                          fontFamily: _fontFamily,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF334155),
                        ),
                      ),
                    ),
                  ),
                  DataCell(
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircleAvatar(
                          radius: 15,
                          backgroundColor: paid
                              ? const Color(0xFFDCFCE7)
                              : const Color(0xFFEEF2FF),
                          child: Text(
                            initials,
                            style: TextStyle(
                              fontFamily: _fontFamily,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: paid
                                  ? const Color(0xFF15803D)
                                  : const Color(0xFF2457D6),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          empName,
                          style: const TextStyle(
                            fontFamily: _fontFamily,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ],
                    ),
                  ),
                  DataCell(
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Text(
                        _shown(payment.department),
                        style: const TextStyle(
                          fontFamily: _fontFamily,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF334155),
                        ),
                      ),
                    ),
                  ),
                  DataCell(
                    Text(
                      _period(payment.payrollMonth, payment.payrollYear),
                      style: _cellTextStyle,
                    ),
                  ),
                  DataCell(
                    Text(
                      _money(payment.netSalary),
                      style: const TextStyle(
                        fontFamily: _fontFamily,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                  DataCell(_statusBadge(paid)),
                  DataCell(
                    Text(_date(payment.paymentDate), style: _cellTextStyle),
                  ),
                  DataCell(
                    Text(_method(payment.paymentMethod), style: _cellTextStyle),
                  ),
                  DataCell(
                    Text(
                      refText,
                      style: TextStyle(
                        fontFamily: _fontFamily,
                        fontSize: 12.5,
                        fontWeight:
                            refText == '—' ? FontWeight.w500 : FontWeight.w600,
                        color: refText == '—'
                            ? const Color(0xFF94A3B8)
                            : const Color(0xFF0F172A),
                      ),
                    ),
                  ),
                  DataCell(
                    Text(_confirmedBy(payment.confirmedBy),
                        style: _cellTextStyle),
                  ),
                  DataCell(
                    paid
                        ? OutlinedButton.icon(
                            key: ValueKey(
                                'payment_history_details_${payment.id}'),
                            onPressed: () =>
                                _showDetails(context, provider, payment),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF0F172A),
                              side: const BorderSide(color: Color(0xFFE2E8F0)),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 9),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              textStyle: const TextStyle(
                                fontFamily: _fontFamily,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            icon:
                                const Icon(Icons.visibility_outlined, size: 15),
                            label: const Text('View Details'),
                          )
                        : const Text(
                            '—',
                            style: TextStyle(
                              fontFamily: _fontFamily,
                              fontSize: 13,
                              color: Color(0xFF94A3B8),
                            ),
                          ),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
        const Divider(height: 1, thickness: 1, color: Color(0xFFF1F5F9)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [
              Text(
                '$totalRecords records · Page ${provider.salaryPaymentHistoryPage} of $totalPages',
                style: const TextStyle(
                  fontFamily: _fontFamily,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF64748B),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _paginationIconButton(
                    tooltip: 'Previous page',
                    icon: Icons.chevron_left_rounded,
                    enabled: canPrev,
                    onPressed: canPrev
                        ? () => provider.setSalaryPaymentHistoryPage(
                            provider.salaryPaymentHistoryPage - 1)
                        : null,
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '${provider.salaryPaymentHistoryPage}',
                      style: const TextStyle(
                        fontFamily: _fontFamily,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _paginationIconButton(
                    tooltip: 'Next page',
                    icon: Icons.chevron_right_rounded,
                    enabled: canNext,
                    onPressed: canNext
                        ? () => provider.setSalaryPaymentHistoryPage(
                            provider.salaryPaymentHistoryPage + 1)
                        : null,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _paginationIconButton({
    required String tooltip,
    required IconData icon,
    required bool enabled,
    required VoidCallback? onPressed,
  }) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: IconButton(
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(
          icon,
          size: 18,
          color: enabled ? const Color(0xFF0F172A) : const Color(0xFF94A3B8),
        ),
      ),
    );
  }

  String _initialsFor(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'EM';
    if (parts.length == 1) {
      return parts.first
          .substring(0, parts.first.length >= 2 ? 2 : 1)
          .toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  Widget _statusBadge(bool paid) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: paid ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: paid ? const Color(0xFFBBF7D0) : const Color(0xFFFDE68A),
          ),
        ),
        child: Text(
          paid ? 'PAID' : 'PENDING',
          style: TextStyle(
            fontFamily: _fontFamily,
            color: paid ? const Color(0xFF15803D) : const Color(0xFFB45309),
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.3,
          ),
        ),
      );

  Widget _emptyState(bool searching) => Padding(
        padding: const EdgeInsets.all(48),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFFEEF2FF),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.history_outlined,
                  size: 24,
                  color: Color(0xFF4F46E5),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                searching
                    ? 'No payment history matches your search.'
                    : 'No salary payment history found for this period.',
                style: const TextStyle(
                  fontFamily: _fontFamily,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0F172A),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              const Text(
                'Try adjusting the month, department, payment status, or search filter.',
                style: TextStyle(
                  fontFamily: _fontFamily,
                  fontSize: 12.5,
                  color: Color(0xFF64748B),
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );

  Widget _errorBanner(String message, VoidCallback retry) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF2F2),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFFECACA)),
        ),
        child: Row(
          children: [
            const Icon(Icons.error_outline_rounded,
                color: Color(0xFFDC2626), size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  fontFamily: _fontFamily,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF991B1B),
                ),
              ),
            ),
            const SizedBox(width: 8),
            TextButton.icon(
              onPressed: retry,
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF991B1B),
                textStyle: const TextStyle(
                  fontFamily: _fontFamily,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('Retry'),
            ),
          ],
        ),
      );
}

String _shown(String? value) =>
    value == null || value.trim().isEmpty ? '—' : value;

String _money(double amount) => '₹ ${amount.toStringAsFixed(2)}';

String _period(int month, int year) => month >= 1 && month <= 12
    ? '${_SalaryPaymentHistoryTabState._months[month - 1]} $year'
    : '$year';

String _date(DateTime? value) {
  if (value == null) return '—';
  return '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';
}

String _dateTime(DateTime? value) {
  if (value == null) return '—';
  final local = value.toLocal();
  return '${_date(local)} ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}

String _method(String? value) {
  switch (value?.toUpperCase()) {
    case 'CASH':
      return 'Cash';
    case 'BANK_TRANSFER':
      return 'Bank Transfer';
    case 'UPI':
      return 'UPI';
    default:
      return '—';
  }
}

String _confirmedBy(SalaryPaymentUser? user) {
  if (user == null) return '—';
  final name = '${user.firstName} ${user.lastName}'.trim();
  return name.isEmpty ? _shown(user.email) : name;
}
