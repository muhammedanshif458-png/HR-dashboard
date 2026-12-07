import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../models/hr_models.dart';
import '../../providers/hr_provider.dart';

/// Displays the two self-service summary and quick-action cards directly above
/// `Member's Leave` on the HR Dashboard:
/// 1. `Attendance & Shift Actions`
/// 2. `Leave Balance & Quick Request`
class DashboardActionPanels extends StatefulWidget {
  const DashboardActionPanels({super.key});

  @override
  State<DashboardActionPanels> createState() => _DashboardActionPanelsState();
}

class _DashboardActionPanelsState extends State<DashboardActionPanels> {
  Timer? _liveDurationTimer;

  @override
  void initState() {
    super.initState();
    _liveDurationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final provider = context.read<HRProvider>();
      final code = provider.dashboardShiftStatusCode;
      if (code == 'CHECKED_IN' || provider.isSelfOnBreak) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _liveDurationTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hrProvider = context.watch<HRProvider>();

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 900;
        if (isWide) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _buildShiftActionsCard(
                    context,
                    hrProvider,
                    stretchVertical: true,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildLeaveBalanceCard(
                    context,
                    hrProvider,
                    stretchVertical: true,
                    stackTiles: false,
                  ),
                ),
              ],
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildShiftActionsCard(context, hrProvider),
            const SizedBox(height: 16),
            _buildLeaveBalanceCard(
              context,
              hrProvider,
              stackTiles: constraints.maxWidth < 380,
            ),
          ],
        );
      },
    );
  }

  BoxDecoration _cardDecoration() {
    return AppTheme.cardDecoration(radius: 22);
  }

  Widget _buildShiftActionsCard(
    BuildContext context,
    HRProvider hrProvider, {
    bool stretchVertical = false,
  }) {
    final hasActiveBreak = hrProvider.isSelfOnBreak;
    final isAlreadyCheckedIn = hrProvider.isSelfCheckedInToday;
    final isLoading = hrProvider.isStaffAttendanceLoading;
    final statusLabel = hrProvider.dashboardShiftStatusLabel;

    final Color badgeBg;
    final Color badgeTextColor;
    switch (statusLabel) {
      case 'ON BREAK':
      case 'LATE CHECK-IN':
        badgeBg = const Color(0xFFFEF3C7);
        badgeTextColor = const Color(0xFFD97706);
        break;
      case 'CHECKED OUT':
      case 'NOT CHECKED IN':
        badgeBg = const Color(0xFFF1F5F9);
        badgeTextColor = const Color(0xFF475569);
        break;
      default:
        badgeBg = const Color(0xFFDCFCE7);
        badgeTextColor = const Color(0xFF10B981);
    }

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: stretchVertical
            ? MainAxisAlignment.spaceBetween
            : MainAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: const Color(0xFFEDEFFE),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Center(
                  child: Icon(
                    Icons.fingerprint_rounded,
                    size: 22,
                    color: Color(0xFF6366F1),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Attendance & Shift Actions',
                      style: TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Today • ${hrProvider.dashboardShiftWindow}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                    color: badgeTextColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: AppTheme.cardDecoration(
              color: const Color(0xFFF8FAFC),
              radius: 14,
              borderColor: AppTheme.innerTileBorder,
              shadows: const [],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildShiftLiveStatusIndicator(
                            hrProvider.dashboardShiftStatusCode,
                            hasActiveBreak: hasActiveBreak,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            hrProvider.dashboardActiveTimerDisplay,
                            key: const ValueKey('dashboard_active_shift_timer'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.6,
                              height: 1.08,
                              color: Color(0xFF0F172A),
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    _buildSummaryStat(
                      label: 'DURATION',
                      value: hrProvider.dashboardDurationDisplay,
                      statusPillText: hasActiveBreak ? 'PAUSED' : null,
                      crossAxisAlignment: CrossAxisAlignment.end,
                    ),
                  ],
                ),
                const Divider(
                  height: 22,
                  thickness: 1,
                  color: AppTheme.innerTileBorder,
                ),
                Row(
                  children: [
                    Expanded(
                      child: _buildSummaryStat(
                        label: 'CHECK-IN',
                        value: hrProvider.dashboardCheckInDisplay,
                      ),
                    ),
                    Expanded(
                      child: _buildSummaryStat(
                        label: 'WORK MODE',
                        value: hrProvider.dashboardWorkModeDisplay,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (hasActiveBreak ||
              hrProvider.dashboardShiftStatusCode == 'CHECKED_IN') ...[
            const SizedBox(height: 12),
            _buildBreakStatusBar(
              hrProvider,
              hasActiveBreak: hasActiveBreak,
            ),
          ],
          const SizedBox(height: 16),
          Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 42,
                      child: ElevatedButton.icon(
                        key: const ValueKey('dashboard_checkin_btn'),
                        onPressed: (isLoading || isAlreadyCheckedIn)
                            ? null
                            : () => _handleCheckIn(context, hrProvider),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0B1324),
                          foregroundColor: Colors.white,
                          disabledBackgroundColor:
                              const Color(0xFF0B1324).withValues(alpha: 0.6),
                          disabledForegroundColor: Colors.white70,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        icon: const Icon(Icons.login_rounded, size: 16),
                        label: const Text(
                          'Check-in',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 42,
                      child: OutlinedButton.icon(
                        key: const ValueKey('dashboard_checkout_btn'),
                        onPressed: isLoading
                            ? null
                            : () => _handleCheckOut(context, hrProvider),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: const Color(0xFFF1F5F9),
                          foregroundColor: const Color(0xFF1E293B),
                          side: const BorderSide(color: Color(0xFFE2E8F0)),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        icon: const Icon(Icons.exit_to_app_rounded, size: 16),
                        label: const Text(
                          'Checkout',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 40,
                child: ElevatedButton.icon(
                  key: const ValueKey('dashboard_break_btn'),
                  onPressed: isLoading
                      ? null
                      : () => _handleBreakAction(
                            context,
                            hrProvider,
                            hasActiveBreak: hasActiveBreak,
                          ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFFEFE0),
                    foregroundColor: const Color(0xFFC2410C),
                    disabledBackgroundColor:
                        const Color(0xFFFFEFE0).withValues(alpha: 0.6),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: Icon(
                    hasActiveBreak
                        ? Icons.stop_circle_outlined
                        : Icons.coffee_outlined,
                    size: 16,
                  ),
                  label: Text(
                    hasActiveBreak ? 'End Break' : 'Lunch / Tea Break',
                    style: const TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildShiftLiveStatusIndicator(
    String statusCode, {
    required bool hasActiveBreak,
  }) {
    final Color dotColor;
    final String text;
    if (hasActiveBreak || statusCode == 'ON_BREAK') {
      dotColor = const Color(0xFFD97706);
      text = 'BREAK PAUSED • ON BREAK';
    } else if (statusCode == 'CHECKED_IN') {
      dotColor = const Color(0xFF10B981);
      text = 'ACTIVE SHIFT • CHECKED IN';
    } else if (statusCode == 'CHECKED_OUT') {
      dotColor = const Color(0xFF475569);
      text = 'SHIFT ENDED • CHECKED OUT';
    } else {
      dotColor = const Color(0xFF94A3B8);
      text = 'SHIFT INACTIVE • READY';
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            color: dotColor,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
              color: dotColor,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBreakStatusBar(
    HRProvider hrProvider, {
    required bool hasActiveBreak,
  }) {
    final breakLabel = hrProvider.activeBreakLabel;
    final startDisplay = hrProvider.activeBreakStartDisplay;
    final elapsedDisplay = hrProvider.activeBreakElapsedDisplay;
    final subtitle = startDisplay != null
        ? '$breakLabel • Started $startDisplay'
        : breakLabel;

    return Container(
      key: ValueKey(
        hasActiveBreak
            ? 'dashboard_active_break_banner'
            : 'dashboard_break_summary_bar',
      ),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(
                Icons.coffee_outlined,
                size: 15,
                color: Color(0xFFC2410C),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Break: ${hrProvider.activeBreakTimerDisplay}',
                      style: const TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFC2410C),
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (hasActiveBreak)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'Break in Progress',
                          style: TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFD97706),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                hrProvider.breakRemainingStatusDisplay,
                key: const ValueKey('dashboard_break_remaining_label'),
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: hrProvider.breakRemainingStatusDisplay
                          .startsWith('Overtime:')
                      ? const Color(0xFFDC2626)
                      : const Color(0xFFD97706),
                ),
              ),
            ],
          ),
          if (hasActiveBreak) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFFB45309),
                    ),
                  ),
                ),
                if (elapsedDisplay.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Break: $elapsedDisplay',
                      style: const TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFD97706),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSummaryStat({
    required String label,
    required String value,
    String? statusPillText,
    CrossAxisAlignment crossAxisAlignment = CrossAxisAlignment.start,
  }) {
    return Column(
      crossAxisAlignment: crossAxisAlignment,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 10,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.6,
            color: Color(0xFF94A3B8),
          ),
        ),
        const SizedBox(height: 5),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0F172A),
                ),
              ),
            ),
            if (statusPillText != null) ...[
              const SizedBox(width: 6),
              Container(
                key: const ValueKey('dashboard_duration_paused_badge'),
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  statusPillText,
                  style: const TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                    color: Color(0xFFD97706),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildLeaveBalanceCard(
    BuildContext context,
    HRProvider hrProvider, {
    bool stretchVertical = false,
    bool stackTiles = false,
  }) {
    final useSelfRequests = hrProvider.dashboardUseSelfLeaveRequestsOnly;
    final displayItems = useSelfRequests
        ? hrProvider.dashboardSelfLeaveRequestItems
            .map(
              (e) => (
                label: e.label,
                dotColor: e.dotColor,
                primaryCount: e.totalRequests as num,
                primaryUnitLabel:
                    e.totalRequests == 1 ? ' Request' : ' Requests',
                used: e.approvedDays,
                statusLine: _formatSelfRequestBreakdown(
                  approvedCount: e.approvedCount,
                  pendingCount: e.pendingCount,
                  rejectedCount: e.rejectedCount,
                  pendingDays: e.pendingDays,
                ),
              ),
            )
            .toList()
        : hrProvider.dashboardLeaveBalanceItems
            .map(
              (e) => (
                label: e.label,
                dotColor: e.dotColor,
                primaryCount: e.available,
                primaryUnitLabel: ' Available',
                used: e.used,
                statusLine: null as String?,
              ),
            )
            .toList();
    final approvedLeave = hrProvider.dashboardLatestSelfApprovedLeave;

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: stretchVertical
            ? MainAxisAlignment.spaceBetween
            : MainAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: const Color(0xFFE6F9ED),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Center(
                  child: Icon(
                    Icons.event_available_outlined,
                    size: 20,
                    color: Color(0xFF10B981),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Leave Balance & Quick Request',
                      style: TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      useSelfRequests
                          ? 'My Leave Requests • ${hrProvider.dashboardLeaveMonthLabel}'
                          : 'Annual Leave Quota • ${hrProvider.dashboardLeaveQuotaYear}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                  ],
                ),
              ),
              if (!stackTiles) ...[
                const SizedBox(width: 8),
                ElevatedButton(
                  key: const ValueKey('dashboard_request_leave_btn'),
                  onPressed: () =>
                      _showQuickRequestLeaveDialog(context, hrProvider),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0B1324),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 11),
                  ),
                  child: const Text(
                    '+ Request Leave',
                    style: TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (stackTiles) ...[
            const SizedBox(height: 12),
            ElevatedButton(
              key: const ValueKey('dashboard_request_leave_btn'),
              onPressed: () =>
                  _showQuickRequestLeaveDialog(context, hrProvider),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0B1324),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              child: const Text(
                '+ Request Leave',
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          if (approvedLeave != null) ...[
            const SizedBox(height: 16),
            _buildLeaveApprovedBanner(approvedLeave),
          ] else if (!stretchVertical)
            const SizedBox(height: 24)
          else
            const SizedBox(height: 16),
          if (stackTiles)
            Column(
              children: [
                for (int i = 0; i < displayItems.length; i++) ...[
                  if (i > 0) const SizedBox(height: 12),
                  _buildBalanceTile(
                    title: displayItems[i].label,
                    dotColor: displayItems[i].dotColor,
                    primaryCount: displayItems[i].primaryCount,
                    primaryUnitLabel: displayItems[i].primaryUnitLabel,
                    used: displayItems[i].used,
                    statusLine: displayItems[i].statusLine,
                  ),
                ],
              ],
            )
          else
            Column(
              children: [
                for (int i = 0; i < displayItems.length; i += 2) ...[
                  if (i > 0) const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildBalanceTile(
                          title: displayItems[i].label,
                          dotColor: displayItems[i].dotColor,
                          primaryCount: displayItems[i].primaryCount,
                          primaryUnitLabel: displayItems[i].primaryUnitLabel,
                          used: displayItems[i].used,
                          statusLine: displayItems[i].statusLine,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: i + 1 < displayItems.length
                            ? _buildBalanceTile(
                                title: displayItems[i + 1].label,
                                dotColor: displayItems[i + 1].dotColor,
                                primaryCount:
                                    displayItems[i + 1].primaryCount,
                                primaryUnitLabel:
                                    displayItems[i + 1].primaryUnitLabel,
                                used: displayItems[i + 1].used,
                                statusLine: displayItems[i + 1].statusLine,
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildLeaveApprovedBanner(LeaveRequest leave) {
    final dateText = _formatShortLeaveDateRange(leave);
    final typeLabel = leave.leaveType.trim().isNotEmpty
        ? leave.leaveType.trim()
        : 'Leave';

    return Container(
      key: const ValueKey('dashboard_leave_status_banner'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFECFDF5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFA7F3D0)),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.85),
              shape: BoxShape.circle,
            ),
            child: const Center(
              child: Icon(
                Icons.check_circle_outline_rounded,
                size: 18,
                color: Color(0xFF10B981),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Leave Request Approved',
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF065F46),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Your $typeLabel for $dateText has been approved by HR.',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF047857),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFA7F3D0)),
            ),
            child: const Text(
              'Approved',
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF10B981),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatShortLeaveDateRange(LeaveRequest leave) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    String fmt(String raw) {
      final dt = DateTime.tryParse(raw.split('T').first);
      if (dt == null) return raw;
      return '${dt.day.toString().padLeft(2, '0')} ${months[dt.month - 1]}';
    }

    final from = fmt(leave.fromDate);
    final to = fmt(leave.toDate);
    if (leave.toDate.trim().isEmpty || from == to) return from;
    return '$from – $to';
  }

  String _formatLeaveCount(num val) =>
      val == val.roundToDouble() ? val.toInt().toString() : val.toString();

  String _formatSelfRequestBreakdown({
    required int approvedCount,
    required int pendingCount,
    required int rejectedCount,
    required num pendingDays,
  }) {
    final parts = <String>[];
    if (approvedCount > 0) parts.add('$approvedCount Approved');
    if (pendingCount > 0) {
      parts.add('$pendingCount Pending (${_formatLeaveCount(pendingDays)}d)');
    }
    if (rejectedCount > 0) parts.add('$rejectedCount Rejected');
    if (parts.isEmpty) return 'No requests yet';
    return parts.join(' • ');
  }

  Widget _buildBalanceTile({
    required String title,
    required Color dotColor,
    required num primaryCount,
    required String primaryUnitLabel,
    required num used,
    String? statusLine,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AppTheme.cardDecoration(
        color: const Color(0xFFFAFAFC),
        radius: 14,
        borderColor: AppTheme.innerTileBorder,
        shadows: AppTheme.subtleCardShadows,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF334155),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text.rich(
                    maxLines: 1,
                    TextSpan(
                      children: [
                        TextSpan(
                          text: _formatLeaveCount(primaryCount),
                          style: const TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                            height: 1.0,
                          ),
                        ),
                        TextSpan(
                          text: primaryUnitLabel,
                          style: const TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF94A3B8),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'Used: ${_formatLeaveCount(used)}',
                maxLines: 1,
                style: const TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
          ),
          if (statusLine != null) ...[
            const SizedBox(height: 6),
            Text(
              statusLine,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 10.5,
                fontWeight: FontWeight.w500,
                color: Color(0xFF64748B),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _handleCheckIn(
      BuildContext context, HRProvider hrProvider) async {
    if (hrProvider.isSelfCheckedInToday) {
      _showFeedback(
        context,
        'You have already checked in for today.',
        isError: true,
      );
      return;
    }
    final ok = await hrProvider.checkInStaff(
      workMode: hrProvider.dashboardWorkModeDisplay,
    );
    if (!context.mounted) return;
    if (ok) {
      await hrProvider.fetchDashboardData();
      if (!context.mounted) return;
      _showFeedback(
        context,
        'Check-in recorded successfully.',
        isError: false,
      );
    } else {
      _showFeedback(
        context,
        hrProvider.staffAttendanceError ?? 'Unable to record check-in.',
        isError: true,
      );
    }
  }

  Future<void> _handleCheckOut(
      BuildContext context, HRProvider hrProvider) async {
    final ok = await hrProvider.checkOutStaff(
      workMode: hrProvider.dashboardWorkModeDisplay,
    );
    if (!context.mounted) return;
    if (ok) {
      await hrProvider.fetchDashboardData();
      if (!context.mounted) return;
      _showFeedback(
        context,
        'Check-out recorded successfully.',
        isError: false,
      );
    } else {
      _showFeedback(
        context,
        hrProvider.staffAttendanceError ?? 'Unable to record check-out.',
        isError: true,
      );
    }
  }

  Future<void> _handleBreakAction(
    BuildContext context,
    HRProvider hrProvider, {
    required bool hasActiveBreak,
  }) async {
    if (hasActiveBreak) {
      final activeBreakId = hrProvider.activeSelfBreakId;
      final ok = await hrProvider.endStaffBreak(activeBreakId: activeBreakId);
      if (!context.mounted) return;
      _showFeedback(
        context,
        ok
            ? 'Break ended successfully.'
            : (hrProvider.staffAttendanceError ?? 'Unable to end break.'),
        isError: !ok,
      );
      return;
    }

    final selectedBreakType = await showDialog<String>(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Text(
            'Select Break Type',
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0F172A),
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _breakOptionTile(
                dialogCtx,
                icon: Icons.free_breakfast_outlined,
                title: 'Tea Break 1',
                value: 'tea_break_1',
              ),
              const SizedBox(height: 8),
              _breakOptionTile(
                dialogCtx,
                icon: Icons.restaurant_outlined,
                title: 'Lunch Break',
                value: 'lunch',
              ),
              const SizedBox(height: 8),
              _breakOptionTile(
                dialogCtx,
                icon: Icons.coffee_outlined,
                title: 'Tea Break 2',
                value: 'tea_break_2',
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: const Text(
                'Cancel',
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF64748B),
                ),
              ),
            ),
          ],
        );
      },
    );

    if (selectedBreakType == null || !context.mounted) return;
    final ok = await hrProvider.startStaffBreak(breakType: selectedBreakType);
    if (!context.mounted) return;
    _showFeedback(
      context,
      ok
          ? 'Break started successfully.'
          : (hrProvider.staffAttendanceError ?? 'Unable to start break.'),
      isError: !ok,
    );
  }

  Widget _breakOptionTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String value,
  }) {
    return InkWell(
      onTap: () => Navigator.of(context).pop(value),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: const Color(0xFFC2410C)),
            const SizedBox(width: 12),
            Text(
              title,
              style: const TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF0F172A),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showQuickRequestLeaveDialog(
      BuildContext context, HRProvider hrProvider) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _QuickRequestLeaveDialog(hrProvider: hrProvider),
    );
  }

  void _showFeedback(
    BuildContext context,
    String message, {
    required bool isError,
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(fontFamily: 'Plus Jakarta Sans'),
        ),
        backgroundColor:
            isError ? const Color(0xFFDC2626) : const Color(0xFF10B981),
      ),
    );
  }
}

class _QuickRequestLeaveDialog extends StatefulWidget {
  final HRProvider hrProvider;

  const _QuickRequestLeaveDialog({required this.hrProvider});

  @override
  State<_QuickRequestLeaveDialog> createState() =>
      _QuickRequestLeaveDialogState();
}

class _QuickRequestLeaveDialogState extends State<_QuickRequestLeaveDialog> {
  final _formKey = GlobalKey<FormState>();
  final _reasonController = TextEditingController();

  String _leaveType = 'CASUAL';
  DateTime _fromDate = DateTime.now();
  DateTime _toDate = DateTime.now();
  bool _isSubmitting = false;
  String? _errorMessage;

  static const _leaveTypes = <Map<String, String>>[
    {'value': 'CASUAL', 'label': 'Paid / Casual Leave'},
    {'value': 'SICK', 'label': 'Sick Leave'},
    {'value': 'ANNUAL', 'label': 'Annual Leave'},
    {'value': 'MEDICAL', 'label': 'Medical Leave'},
    {'value': 'UNPAID', 'label': 'Unpaid Leave'},
  ];

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  String _formatDate(DateTime dt) =>
      '${dt.year.toString().padLeft(4, '0')}-'
      '${dt.month.toString().padLeft(2, '0')}-'
      '${dt.day.toString().padLeft(2, '0')}';

  Future<void> _pickDate({required bool isFrom}) async {
    final initial = isFrom ? _fromDate : _toDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isFrom) {
        _fromDate = picked;
        if (_toDate.isBefore(_fromDate)) {
          _toDate = picked;
        }
      } else {
        _toDate = picked.isBefore(_fromDate) ? _fromDate : picked;
      }
    });
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final ok = await widget.hrProvider.applyLeaveRequest(
      leaveType: _leaveType,
      fromDate: _formatDate(_fromDate),
      toDate: _formatDate(_toDate),
      reason: _reasonController.text.trim(),
    );

    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Leave request submitted successfully.',
            style: TextStyle(fontFamily: 'Plus Jakarta Sans'),
          ),
          backgroundColor: Color(0xFF10B981),
        ),
      );
    } else {
      setState(() {
        _isSubmitting = false;
        _errorMessage = widget.hrProvider.leavesError ??
            'Failed to submit leave request.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE6F9ED),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.event_available_outlined,
                          color: Color(0xFF10B981),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Request Leave',
                              style: TextStyle(
                                fontFamily: 'Plus Jakarta Sans',
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            Text(
                              'Submit a leave request or review team requests.',
                              style: TextStyle(
                                fontFamily: 'Plus Jakarta Sans',
                                fontSize: 12,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: _isSubmitting
                            ? null
                            : () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_rounded,
                            size: 20, color: Color(0xFF64748B)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  if (_errorMessage != null) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFFCA5A5)),
                      ),
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 12,
                          color: Color(0xFF991B1B),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  const Text(
                    'Leave Type',
                    style: TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF334155),
                    ),
                  ),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    initialValue: _leaveType,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                    ),
                    items: _leaveTypes
                        .map((e) => DropdownMenuItem<String>(
                              value: e['value'],
                              child: Text(
                                e['label']!,
                                style: const TextStyle(
                                  fontFamily: 'Plus Jakarta Sans',
                                  fontSize: 13,
                                ),
                              ),
                            ))
                        .toList(),
                    onChanged: _isSubmitting
                        ? null
                        : (v) {
                            if (v != null) setState(() => _leaveType = v);
                          },
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _buildDatePickerField(
                          label: 'From Date',
                          value: _formatDate(_fromDate),
                          onTap: _isSubmitting
                              ? null
                              : () => _pickDate(isFrom: true),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildDatePickerField(
                          label: 'To Date',
                          value: _formatDate(_toDate),
                          onTap: _isSubmitting
                              ? null
                              : () => _pickDate(isFrom: false),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Reason',
                    style: TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF334155),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _reasonController,
                    maxLines: 3,
                    enabled: !_isSubmitting,
                    decoration: InputDecoration(
                      hintText: 'Enter reason for leave request...',
                      hintStyle: const TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: 13,
                        color: Color(0xFF94A3B8),
                      ),
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                    ),
                    validator: (val) => (val == null || val.trim().isEmpty)
                        ? 'Please enter a reason'
                        : null,
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 10,
                      children: [
                        TextButton(
                          onPressed: _isSubmitting
                              ? null
                              : () {
                                  Navigator.of(context).pop();
                                  widget.hrProvider.navigateToLeaveManagement();
                                },
                          child: const Text(
                            'Leave Management',
                            style: TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF2457D6),
                            ),
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextButton(
                              onPressed: _isSubmitting
                                  ? null
                                  : () => Navigator.of(context).pop(),
                              child: const Text(
                                'Cancel',
                                style: TextStyle(
                                  fontFamily: 'Plus Jakarta Sans',
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            ElevatedButton(
                              key: const ValueKey(
                                  'dashboard_submit_leave_request_btn'),
                              onPressed: _isSubmitting ? null : _submit,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0B1324),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(24),
                                ),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 18, vertical: 12),
                              ),
                              child: _isSubmitting
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text(
                                      'Submit Request',
                                      style: TextStyle(
                                        fontFamily: 'Plus Jakarta Sans',
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDatePickerField({
    required String label,
    required String value,
    required VoidCallback? onTap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFF334155),
          ),
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 13,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const Icon(Icons.calendar_today_outlined,
                    size: 15, color: Color(0xFF64748B)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
