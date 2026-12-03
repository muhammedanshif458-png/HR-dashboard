import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/hr_models.dart';
import '../../providers/hr_provider.dart';

class SalaryPaymentsTab extends StatefulWidget {
  const SalaryPaymentsTab({super.key});

  @override
  State<SalaryPaymentsTab> createState() => _SalaryPaymentsTabState();
}

class _SalaryPaymentsTabState extends State<SalaryPaymentsTab> {
  static const _fontFamily = 'Plus Jakarta Sans';

  static const _departmentOptions = <String>[
    'all',
    'Tech',
    'Telecalling',
    'Management',
  ];

  static const _cardTitles = [
    'Total Employees',
    'Total Net Salary',
    'Paid Employees',
    'Pending Employees',
    'Total Paid Amount',
    'Total Pending Amount',
  ];

  static const _tableHeadings = {
    'Total Employees': 'All Employee Salary Details',
    'Total Net Salary': 'All Net Salary Details',
    'Paid Employees': 'Paid Employees',
    'Pending Employees': 'Pending Employees',
    'Total Paid Amount': 'Paid Salary Details',
    'Total Pending Amount': 'Pending Salary Details',
  };

  static const _months = [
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

  late final TextEditingController _searchController;
  final GlobalKey _tableSectionKey = GlobalKey();
  String _selectedSummaryCard = 'Total Employees';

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
          current.setSalaryPaymentDepartment('all', paymentsOnly: true);
        }
      });
    }
    if (provider.salaryPaymentStatusFilter == 'PAID') {
      _selectedSummaryCard = 'Paid Employees';
    } else if (provider.salaryPaymentStatusFilter == 'PENDING') {
      _selectedSummaryCard = 'Pending Employees';
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<HRProvider>();
    final summary = provider.salaryPaymentSummary;
    final year = provider.salaryPaymentYear;
    final selectedDepartment =
        _departmentOptions.contains(provider.salaryPaymentDepartment)
            ? provider.salaryPaymentDepartment
            : 'all';

    return LayoutBuilder(builder: (context, constraints) {
      final isCompact = constraints.maxWidth < 640;
      final horizontalPad = isCompact ? 16.0 : 28.0;
      final contentWidth =
          (constraints.maxWidth - (horizontalPad * 2)).clamp(240.0, 2400.0);
      final columns = contentWidth < 560
          ? 1
          : contentWidth < 960
              ? 2
              : 3;
      final cardWidth = (contentWidth - (columns - 1) * 16) / columns;
      final years = <int>{
        for (var item = DateTime.now().year - 5;
            item <= DateTime.now().year + 1;
            item++)
          item,
        year,
      }.toList()
        ..sort();

      final totalDisplayCount = provider.salaryPaymentTotal > 0
          ? provider.salaryPaymentTotal
          : provider.salaryPayments.length;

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

            // ── Pastel Summary Metric Cards Grid ──
            Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                _summaryCard(
                  'Total Employees',
                  summary?.totalEmployees.toString() ?? '—',
                  Icons.groups_outlined,
                  const Color(0xFF2457D6),
                  const Color(0xFFE5F3FE),
                  cardWidth,
                  selected: _selectedSummaryCard == _cardTitles[0],
                  onTap: () =>
                      _selectSummaryCard(provider, _cardTitles[0], 'all'),
                ),
                _summaryCard(
                  'Total Net Salary',
                  summary == null
                      ? '—'
                      : '₹ ${summary.totalSalary.toStringAsFixed(2)}',
                  Icons.account_balance_wallet_outlined,
                  const Color(0xFF7C3AED),
                  const Color(0xFFF0EEFE),
                  cardWidth,
                  selected: _selectedSummaryCard == _cardTitles[1],
                  onTap: () =>
                      _selectSummaryCard(provider, _cardTitles[1], 'all'),
                ),
                _summaryCard(
                  'Paid Employees',
                  summary?.paidEmployees.toString() ?? '—',
                  Icons.check_circle_outline_rounded,
                  const Color(0xFF059669),
                  const Color(0xFFE6F9ED),
                  cardWidth,
                  selected: _selectedSummaryCard == _cardTitles[2],
                  onTap: () =>
                      _selectSummaryCard(provider, _cardTitles[2], 'PAID'),
                ),
                _summaryCard(
                  'Pending Employees',
                  summary?.pendingEmployees.toString() ?? '—',
                  Icons.pending_outlined,
                  const Color(0xFFD97706),
                  const Color(0xFFFFEAD8),
                  cardWidth,
                  selected: _selectedSummaryCard == _cardTitles[3],
                  onTap: () =>
                      _selectSummaryCard(provider, _cardTitles[3], 'PENDING'),
                ),
                _summaryCard(
                  'Total Paid Amount',
                  summary == null
                      ? '—'
                      : '₹ ${summary.paidAmount.toStringAsFixed(2)}',
                  Icons.payments_outlined,
                  const Color(0xFF059669),
                  const Color(0xFFE6F9ED),
                  cardWidth,
                  selected: _selectedSummaryCard == _cardTitles[4],
                  onTap: () =>
                      _selectSummaryCard(provider, _cardTitles[4], 'PAID'),
                ),
                _summaryCard(
                  'Total Pending Amount',
                  summary == null
                      ? '—'
                      : '₹ ${summary.pendingAmount.toStringAsFixed(2)}',
                  Icons.schedule_outlined,
                  const Color(0xFFD97706),
                  const Color(0xFFFEF8D8),
                  cardWidth,
                  selected: _selectedSummaryCard == _cardTitles[5],
                  onTap: () =>
                      _selectSummaryCard(provider, _cardTitles[5], 'PENDING'),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // ── Error Banners ──
            if (provider.salaryPaymentsError != null)
              _errorBanner(
                  provider.salaryPaymentsError!, () => _refresh(provider)),
            if (provider.salaryPaymentSummaryError != null && summary == null)
              _errorBanner(provider.salaryPaymentSummaryError!,
                  provider.loadSalaryPaymentSummary),

            // ── Main Salary Payments Table Card ──
            Container(
              key: _tableSectionKey,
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
                            Flexible(
                              child: Text(
                                _tableHeadings[_selectedSummaryCard] ??
                                    _headingForStatus(
                                        provider.salaryPaymentStatusFilter),
                                key: const ValueKey(
                                    'salary_payment_table_heading'),
                                style: const TextStyle(
                                  fontFamily: _fontFamily,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0F172A),
                                ),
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
                                '$totalDisplayCount employees',
                                key: const ValueKey(
                                    'salary_payment_filtered_count'),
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
                  if (provider.isSalaryPaymentsLoading &&
                      provider.salaryPayments.isNotEmpty)
                    const LinearProgressIndicator(
                      minHeight: 2,
                      color: Color(0xFF2457D6),
                      backgroundColor: Color(0xFFEFF6FF),
                    )
                  else
                    const Divider(
                        height: 1, thickness: 1, color: Color(0xFFF1F5F9)),
                  if (provider.isSalaryPaymentsLoading &&
                      provider.salaryPayments.isEmpty)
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
                              'Loading salary payments...',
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
                  else if (!provider.hasLoadedSalaryPayments &&
                      provider.salaryPaymentsError == null)
                    Padding(
                      padding: const EdgeInsets.all(44),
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
                                Icons.payments_outlined,
                                color: Color(0xFF4F46E5),
                                size: 24,
                              ),
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              'Salary payments not loaded',
                              style: TextStyle(
                                fontFamily: _fontFamily,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Load monthly salary payment records for the selected period.',
                              style: TextStyle(
                                fontFamily: _fontFamily,
                                fontSize: 12.5,
                                color: Color(0xFF64748B),
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              onPressed: () => _refresh(provider),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0F172A),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 18, vertical: 11),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                textStyle: const TextStyle(
                                  fontFamily: _fontFamily,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              icon:
                                  const Icon(Icons.download_outlined, size: 17),
                              label: const Text('Load Salary Payments'),
                            ),
                          ],
                        ),
                      ),
                    )
                  else if (provider.salaryPayments.isEmpty &&
                      provider.salaryPaymentsError == null)
                    _emptyState(
                        provider.salaryPaymentSearchQuery.trim().isNotEmpty)
                  else if (provider.salaryPayments.isNotEmpty)
                    _paymentTable(provider),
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
                  Icons.payments_outlined,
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
                      'Salary Payments',
                      style: TextStyle(
                        fontFamily: _fontFamily,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Manage employee monthly salary payments and track payment status.',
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
                  key: const ValueKey('salary_payment_refresh'),
                  tooltip: 'Refresh Salary Payments',
                  onPressed: provider.isSalaryPaymentsLoading ||
                          provider.isSalaryPaymentSummaryLoading
                      ? null
                      : () => _refresh(provider),
                  icon: provider.isSalaryPaymentsLoading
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
                  isExpanded: true,
                  key: ValueKey(
                      'salary_payment_month_${provider.salaryPaymentMonth}'),
                  initialValue: provider.salaryPaymentMonth,
                  style: _dropdownTextStyle,
                  icon: const Icon(Icons.keyboard_arrow_down_rounded,
                      size: 18, color: Color(0xFF64748B)),
                  decoration: _filterInputDecoration(labelText: 'Month'),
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
                          paymentsOnly: true);
                    }
                  },
                ),
              ),
              SizedBox(
                width: fieldWidth(120),
                child: DropdownButtonFormField<int>(
                  isExpanded: true,
                  key: ValueKey('salary_payment_year_$year'),
                  initialValue: year,
                  style: _dropdownTextStyle,
                  icon: const Icon(Icons.keyboard_arrow_down_rounded,
                      size: 18, color: Color(0xFF64748B)),
                  decoration: _filterInputDecoration(labelText: 'Year'),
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
                          paymentsOnly: true);
                    }
                  },
                ),
              ),
              SizedBox(
                width: fieldWidth(205),
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  key: ValueKey(
                      'salary_payment_department_$selectedDepartment'),
                  initialValue: selectedDepartment,
                  style: _dropdownTextStyle,
                  icon: const Icon(Icons.keyboard_arrow_down_rounded,
                      size: 18, color: Color(0xFF64748B)),
                  decoration: _filterInputDecoration(labelText: 'Department'),
                  items: _departmentOptions
                      .map((item) => DropdownMenuItem(
                            value: item,
                            child: Text(
                              item == 'all' ? 'All Departments' : item,
                              style: _dropdownTextStyle,
                            ),
                          ))
                      .toList(),
                  onChanged: (department) {
                    if (department != null) {
                      provider.setSalaryPaymentDepartment(department,
                          paymentsOnly: true);
                    }
                  },
                ),
              ),
              SizedBox(
                width: fieldWidth(165),
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  key: ValueKey(
                      'salary_payment_status_${provider.salaryPaymentStatusFilter}'),
                  initialValue: provider.salaryPaymentStatusFilter,
                  style: _dropdownTextStyle,
                  icon: const Icon(Icons.keyboard_arrow_down_rounded,
                      size: 18, color: Color(0xFF64748B)),
                  decoration:
                      _filterInputDecoration(labelText: 'Payment Status'),
                  items: const [
                    DropdownMenuItem(
                        value: 'all',
                        child: Text('All Statuses', style: _dropdownTextStyle)),
                    DropdownMenuItem(
                        value: 'PENDING',
                        child: Text('Pending', style: _dropdownTextStyle)),
                    DropdownMenuItem(
                        value: 'PAID',
                        child: Text('Paid', style: _dropdownTextStyle)),
                  ],
                  onChanged: (status) {
                    if (status != null) {
                      setState(() => _selectedSummaryCard = '');
                      provider.setSalaryPaymentStatus(status,
                          paymentsOnly: true);
                    }
                  },
                ),
              ),
              SizedBox(
                width: fieldWidth(255),
                child: TextField(
                  key: const ValueKey('salary_payment_search'),
                  controller: _searchController,
                  style: _dropdownTextStyle,
                  decoration: _filterInputDecoration(
                    labelText: 'Employee search',
                    hintText: 'Name or employee ID',
                    prefixIcon: const Icon(Icons.search_rounded,
                        size: 18, color: Color(0xFF94A3B8)),
                    suffixIcon: _searchController.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear employee search',
                            onPressed: () {
                              _searchController.clear();
                              provider.setSalaryPaymentSearch('',
                                  paymentsOnly: true);
                            },
                            icon: const Icon(Icons.close_rounded,
                                size: 17, color: Color(0xFF64748B)),
                          ),
                  ),
                  onChanged: (search) => provider.setSalaryPaymentSearch(search,
                      paymentsOnly: true),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static const _dropdownTextStyle = TextStyle(
    fontFamily: _fontFamily,
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: Color(0xFF0F172A),
  );

  InputDecoration _filterInputDecoration({
    required String labelText,
    String? hintText,
    Widget? prefixIcon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: labelText,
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
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
  }

  String _headingForStatus(String status) => switch (status) {
        'PAID' => 'Paid Employees',
        'PENDING' => 'Pending Employees',
        _ => 'All Employee Salary Details',
      };

  void _selectSummaryCard(HRProvider provider, String title, String status) {
    final normalized = status == 'all' ? 'all' : status;
    if (_selectedSummaryCard == title &&
        provider.salaryPaymentStatusFilter == normalized) {
      return;
    }
    setState(() => _selectedSummaryCard = title);
    provider.setSalaryPaymentStatus(normalized, paymentsOnly: true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final sectionContext = _tableSectionKey.currentContext;
        if (sectionContext != null) {
          Scrollable.ensureVisible(sectionContext,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut);
        }
      }
    });
  }

  Widget _summaryCard(
    String title,
    String value,
    IconData icon,
    Color color,
    Color backgroundColor,
    double width, {
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: ValueKey(
            'salary_payment_summary_${title.toLowerCase().replaceAll(' ', '_')}'),
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: AnimatedContainer(
          key: ValueKey(
              'salary_payment_summary_card_${title.toLowerCase().replaceAll(' ', '_')}'),
          width: width,
          height: 126,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: backgroundColor,
            border: Border.all(
              color: selected ? color : const Color(0x00FFFFFF),
              width: selected ? 2 : 1,
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          duration: const Duration(milliseconds: 160),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Icon(icon, color: color, size: 17),
                    ),
                  ),
                  Container(
                    width: 26,
                    height: 26,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Icon(
                        Icons.chevron_right_rounded,
                        size: 17,
                        color: selected ? color : const Color(0xFF94A3B8),
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                title,
                style: const TextStyle(
                  fontFamily: _fontFamily,
                  fontSize: 12.5,
                  color: Color(0xFF475569),
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                value,
                style: const TextStyle(
                  fontFamily: _fontFamily,
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                  height: 1.05,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _errorBanner(String message, VoidCallback retry) => Container(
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
                key: const ValueKey('salary_payment_error'),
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

  Widget _emptyState(bool isSearch) => Padding(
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
                  Icons.payments_outlined,
                  size: 24,
                  color: Color(0xFF4F46E5),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                isSearch
                    ? 'No employees match your search.'
                    : 'No salary payments found for this period.',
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

  Widget _paymentTable(HRProvider provider) => SingleChildScrollView(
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
                label:
                    Text('Monthly Base Salary', style: _columnHeadingStyle)),
            DataColumn(
                label: Text('Total Present', style: _columnHeadingStyle)),
            DataColumn(
                label: Text('Paid Leave Days', style: _columnHeadingStyle)),
            DataColumn(label: Text('LOP Days', style: _columnHeadingStyle)),
            DataColumn(label: Text('Payable Days', style: _columnHeadingStyle)),
            DataColumn(label: Text('Net Salary', style: _columnHeadingStyle)),
            DataColumn(
                label: Text('Payment Status', style: _columnHeadingStyle)),
            DataColumn(label: Text('Action', style: _columnHeadingStyle)),
          ],
          rows: provider.salaryPayments.map((payment) {
            final paid = payment.status == 'PAID';
            final initials = _initialsFor(payment.employeeName);
            return DataRow(
              cells: [
                DataCell(
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      payment.employeeId,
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
                        payment.employeeName,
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
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Text(
                      payment.department,
                      style: const TextStyle(
                        fontFamily: _fontFamily,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF334155),
                      ),
                    ),
                  ),
                ),
                DataCell(Text(_money(payment.monthlyBaseSalary),
                    style: _cellTextStyle)),
                // Backend totalPresentDays combines office and WFH days.
                DataCell(Text(payment.totalPresentDays.toStringAsFixed(1),
                    style: _cellTextStyle)),
                DataCell(Text(payment.paidLeaveDays.toStringAsFixed(1),
                    style: _cellTextStyle)),
                DataCell(
                  Text(
                    payment.lopDays.toStringAsFixed(1),
                    style: TextStyle(
                      fontFamily: _fontFamily,
                      fontSize: 13,
                      fontWeight:
                          payment.lopDays > 0 ? FontWeight.w700 : FontWeight.w500,
                      color: payment.lopDays > 0
                          ? const Color(0xFFDC2626)
                          : const Color(0xFF64748B),
                    ),
                  ),
                ),
                DataCell(
                  Text(
                    payment.payableDays.toStringAsFixed(1),
                    style: const TextStyle(
                      fontFamily: _fontFamily,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF0F172A),
                    ),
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
                DataCell(_statusBadge(payment.status)),
                DataCell(
                  paid
                      ? OutlinedButton.icon(
                          key: ValueKey('view_salary_payment_${payment.id}'),
                          onPressed: provider.isSalaryPaymentDetailLoading
                              ? null
                              : () => _showDetails(context, provider, payment),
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
                          icon: const Icon(Icons.visibility_outlined, size: 15),
                          label: const Text('View Payment Details'),
                        )
                      : ElevatedButton.icon(
                          key: ValueKey('mark_salary_payment_${payment.id}'),
                          onPressed: provider.isMarkSalaryPaymentLoading
                              ? null
                              : () => showDialog<void>(
                                    context: context,
                                    builder: (_) => _MarkSalaryPaymentDialog(
                                        payment: payment),
                                  ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF2457D6),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 9),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            textStyle: const TextStyle(
                              fontFamily: _fontFamily,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          icon: provider.isMarkSalaryPaymentLoading
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.payments_outlined, size: 15),
                          label: const Text('Mark as Paid'),
                        ),
                ),
              ],
            );
          }).toList(),
        ),
      );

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

  Widget _statusBadge(String status) {
    final paid = status == 'PAID';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: paid ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: paid ? const Color(0xFFBBF7D0) : const Color(0xFFFDE68A),
        ),
      ),
      child: Text(
        status,
        style: TextStyle(
          fontFamily: _fontFamily,
          color: paid ? const Color(0xFF15803D) : const Color(0xFFB45309),
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.3,
        ),
      ),
    );
  }

  Future<void> _refresh(HRProvider provider) async {
    await provider.loadSalaryPayments(page: 1);
  }

  void _showDetails(
      BuildContext context, HRProvider provider, SalaryPayment payment) {
    provider.loadSalaryPaymentDetails(payment.id);
    showDialog<void>(
      context: context,
      builder: (_) => _SalaryPaymentDetailsDialog(paymentId: payment.id),
    );
  }

  String _money(double value) => '₹ ${value.toStringAsFixed(2)}';
}

class _MarkSalaryPaymentDialog extends StatefulWidget {
  final SalaryPayment payment;
  const _MarkSalaryPaymentDialog({required this.payment});

  @override
  State<_MarkSalaryPaymentDialog> createState() =>
      _MarkSalaryPaymentDialogState();
}

class _MarkSalaryPaymentDialogState extends State<_MarkSalaryPaymentDialog> {
  static const _fontFamily = 'Plus Jakarta Sans';

  final _formKey = GlobalKey<FormState>();
  final _dateController = TextEditingController();
  final _referenceController = TextEditingController();
  final _remarksController = TextEditingController();
  String? _method;

  @override
  void dispose() {
    _dateController.dispose();
    _referenceController.dispose();
    _remarksController.dispose();
    super.dispose();
  }

  DateTime? _parseDate(String input) {
    final value = input.trim();
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) return null;
    final parts = value.split('-').map(int.tryParse).toList();
    if (parts.any((part) => part == null)) return null;
    final date = DateTime(parts[0]!, parts[1]!, parts[2]!);
    if (date.year != parts[0] ||
        date.month != parts[1] ||
        date.day != parts[2]) {
      return null;
    }
    return date;
  }

  InputDecoration _dialogInputDecoration({
    required String labelText,
    String? hintText,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: labelText,
      labelStyle: const TextStyle(
        fontFamily: _fontFamily,
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: Color(0xFF64748B),
      ),
      hintText: hintText,
      hintStyle: const TextStyle(
        fontFamily: _fontFamily,
        fontSize: 12.5,
        color: Color(0xFF94A3B8),
      ),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: const Color(0xFFF8FAFC),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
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
  }

  @override
  Widget build(BuildContext context) => Consumer<HRProvider>(
        builder: (context, provider, _) => AlertDialog(
          key: const ValueKey('salary_payment_form_dialog'),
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
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.payments_outlined,
                  color: Color(0xFF2457D6),
                  size: 19,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Mark as Paid',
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
            width: 440,
            child: Form(
              key: _formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.payment.employeeName,
                            style: const TextStyle(
                              fontFamily: _fontFamily,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.payment.employeeId,
                            style: const TextStyle(
                              fontFamily: _fontFamily,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF64748B),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border:
                                  Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: Text(
                              '${_months[widget.payment.payrollMonth - 1]} ${widget.payment.payrollYear} · ${_money(widget.payment.netSalary)}',
                              style: const TextStyle(
                                fontFamily: _fontFamily,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      key: const ValueKey('salary_payment_date'),
                      controller: _dateController,
                      style: const TextStyle(
                        fontFamily: _fontFamily,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF0F172A),
                      ),
                      decoration: _dialogInputDecoration(
                        labelText: 'Payment date',
                        hintText: 'YYYY-MM-DD',
                        suffixIcon: IconButton(
                          tooltip: 'Choose payment date',
                          icon: const Icon(Icons.calendar_today_outlined,
                              size: 18, color: Color(0xFF64748B)),
                          onPressed: () async {
                            final today = DateTime.now();
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: today,
                              firstDate: DateTime(2000),
                              lastDate: DateTime(2100),
                            );
                            if (picked != null) {
                              setState(() {
                                _dateController.text =
                                    '${picked.year.toString().padLeft(4, '0')}-'
                                    '${picked.month.toString().padLeft(2, '0')}-'
                                    '${picked.day.toString().padLeft(2, '0')}';
                              });
                            }
                          },
                        ),
                      ),
                      validator: (value) => _parseDate(value ?? '') == null
                          ? 'Enter a valid payment date (YYYY-MM-DD)'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      key: const ValueKey('salary_payment_method'),
                      initialValue: _method,
                      style: const TextStyle(
                        fontFamily: _fontFamily,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF0F172A),
                      ),
                      icon: const Icon(Icons.keyboard_arrow_down_rounded,
                          size: 18, color: Color(0xFF64748B)),
                      decoration: _dialogInputDecoration(
                        labelText: 'Payment method',
                      ),
                      hint: const Text(
                        'Select payment method',
                        style: TextStyle(
                          fontFamily: _fontFamily,
                          fontSize: 12.5,
                          color: Color(0xFF94A3B8),
                        ),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'CASH', child: Text('Cash')),
                        DropdownMenuItem(
                            value: 'BANK_TRANSFER',
                            child: Text('Bank Transfer')),
                        DropdownMenuItem(value: 'UPI', child: Text('UPI')),
                      ],
                      onChanged: provider.isMarkSalaryPaymentLoading
                          ? null
                          : (value) => setState(() => _method = value),
                      validator: (value) =>
                          value == null ? 'Select a payment method' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      key: const ValueKey('salary_payment_reference'),
                      controller: _referenceController,
                      style: const TextStyle(
                        fontFamily: _fontFamily,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF0F172A),
                      ),
                      decoration: _dialogInputDecoration(
                        labelText: 'Transaction reference',
                      ),
                      validator: (value) =>
                          (_method == 'BANK_TRANSFER' || _method == 'UPI') &&
                                  (value == null || value.trim().isEmpty)
                              ? 'Transaction reference is required'
                              : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      key: const ValueKey('salary_payment_remarks'),
                      controller: _remarksController,
                      style: const TextStyle(
                        fontFamily: _fontFamily,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF0F172A),
                      ),
                      decoration: _dialogInputDecoration(
                        labelText: 'Remarks (optional)',
                      ),
                      maxLines: 2,
                    ),
                    if (provider.markSalaryPaymentError != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFFECACA)),
                        ),
                        child: Text(
                          provider.markSalaryPaymentError!,
                          key: const ValueKey('salary_payment_submit_error'),
                          style: const TextStyle(
                            fontFamily: _fontFamily,
                            color: Color(0xFFB91C1C),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          actions: [
            OutlinedButton(
              onPressed: provider.isMarkSalaryPaymentLoading
                  ? null
                  : () => Navigator.pop(context),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF334155),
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
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              key: const ValueKey('salary_payment_review'),
              onPressed: provider.isMarkSalaryPaymentLoading ? null : _review,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2457D6),
                foregroundColor: Colors.white,
                elevation: 0,
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                textStyle: const TextStyle(
                  fontFamily: _fontFamily,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: provider.isMarkSalaryPaymentLoading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Review Payment'),
            ),
          ],
        ),
      );

  Future<void> _review() async {
    if (!_formKey.currentState!.validate()) return;
    final paymentDate = _parseDate(_dateController.text)!;
    final method = _method!;
    final payment = widget.payment;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (confirmContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        titlePadding: const EdgeInsets.fromLTRB(24, 22, 24, 0),
        contentPadding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
        actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        title: const Text(
          'Confirm Salary Payment',
          style: TextStyle(
            fontFamily: _fontFamily,
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: Color(0xFF0F172A),
          ),
        ),
        content: Text(
          'Confirm ${payment.employeeName} (${payment.employeeId}) was paid '
          '${_money(payment.netSalary)} for '
          '${_months[payment.payrollMonth - 1]} ${payment.payrollYear}?',
          style: const TextStyle(
            fontFamily: _fontFamily,
            fontSize: 13.5,
            color: Color(0xFF334155),
            height: 1.5,
          ),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(confirmContext, false),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF334155),
              side: const BorderSide(color: Color(0xFFE2E8F0)),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              textStyle: const TextStyle(
                fontFamily: _fontFamily,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            child: const Text('Back'),
          ),
          ElevatedButton(
            key: const ValueKey('salary_payment_confirm'),
            onPressed: () => Navigator.pop(confirmContext, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2457D6),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              textStyle: const TextStyle(
                fontFamily: _fontFamily,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: const Text('Confirm Payment'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final provider = context.read<HRProvider>();
    final success = await provider.markSalaryPaymentPaid(
      payment.id,
      ConfirmSalaryPaymentRequest(
        paymentDate: paymentDate,
        paymentMethod: method,
        transactionReference: _referenceController.text.trim(),
        remarks: _remarksController.text.trim(),
      ),
    );
    if (!mounted) return;
    if (success) Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(
        success
            ? 'Salary payment marked as paid.'
            : provider.markSalaryPaymentError ??
                'Unable to confirm salary payment.',
        style: const TextStyle(fontFamily: _fontFamily),
      ),
      backgroundColor:
          success ? const Color(0xFF059669) : const Color(0xFFDC2626),
    ));
  }

  static const _months = [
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

  String _money(double value) => '₹ ${value.toStringAsFixed(2)}';
}

class _SalaryPaymentDetailsDialog extends StatelessWidget {
  static const _fontFamily = 'Plus Jakarta Sans';

  final String paymentId;
  const _SalaryPaymentDetailsDialog({required this.paymentId});

  @override
  Widget build(BuildContext context) => Consumer<HRProvider>(
        builder: (context, provider, _) {
          final payment = provider.selectedSalaryPayment;
          final isSelectedPayment = payment?.id == paymentId;
          return AlertDialog(
            key: const ValueKey('salary_payment_details_dialog'),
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
              width: 440,
              child: provider.isSalaryPaymentDetailLoading && !isSelectedPayment
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 28),
                      child: Center(
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    )
                  : provider.salaryPaymentDetailError != null &&
                          !isSelectedPayment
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
                                provider.salaryPaymentDetailError!,
                                key: const ValueKey(
                                    'salary_payment_detail_error'),
                                style: const TextStyle(
                                  fontFamily: _fontFamily,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF991B1B),
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextButton(
                                onPressed: () => provider
                                    .loadSalaryPaymentDetails(paymentId),
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        )
                      : payment == null || !isSelectedPayment
                          ? const SizedBox.shrink()
                          : Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(12),
                                border:
                                    Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _detailLine('Employee', payment.employeeName),
                                  _detailLine(
                                      'Employee ID', payment.employeeId),
                                  _detailLine('Department', payment.department),
                                  _detailLine('Payroll month',
                                      '${_MarkSalaryPaymentDialogState._months[payment.payrollMonth - 1]} ${payment.payrollYear}'),
                                  _detailLine('Net salary',
                                      '₹ ${payment.netSalary.toStringAsFixed(2)}'),
                                  const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 6),
                                    child: Divider(
                                        height: 1, color: Color(0xFFE2E8F0)),
                                  ),
                                  _detailLine(
                                      'Payment date',
                                      payment.paymentDate == null
                                          ? '—'
                                          : _formatDate(payment.paymentDate!)),
                                  _detailLine('Payment method',
                                      payment.paymentMethod ?? '—'),
                                  _detailLine(
                                      'Transaction reference',
                                      payment.transactionReference.isEmpty
                                          ? '—'
                                          : payment.transactionReference),
                                  _detailLine(
                                      'Remarks',
                                      payment.remarks.isEmpty
                                          ? '—'
                                          : payment.remarks),
                                  _detailLine(
                                      'Confirmed by',
                                      payment.confirmedBy == null
                                          ? '—'
                                          : '${payment.confirmedBy!.firstName} ${payment.confirmedBy!.lastName}'
                                              .trim()),
                                  _detailLine(
                                      'Confirmed at',
                                      payment.confirmedAt == null
                                          ? '—'
                                          : payment.confirmedAt!
                                              .toLocal()
                                              .toString()),
                                ],
                              ),
                            ),
            ),
            actions: [
              OutlinedButton(
                onPressed: () => Navigator.pop(context),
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
      );

  static Widget _detailLine(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 145,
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

  static String _formatDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
