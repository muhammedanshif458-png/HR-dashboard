import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/hr_provider.dart';
import '../models/notification_item.dart';
import '../models/hr_models.dart';
import '../models/staff.dart';
import '../features/leaves/leave_management_view.dart';
import '../core/config.dart';

class Header extends StatelessWidget implements PreferredSizeWidget {
  const Header({super.key});

  @override
  Widget build(BuildContext context) {
    final hrProvider = context.watch<HRProvider>();
    final currentUser = hrProvider.currentUser;

    if (currentUser == null) return const SizedBox.shrink();

    if (!hrProvider.hasLoadedNotifications &&
        !hrProvider.isNotificationsLoading &&
        !hrProvider.isStaffUser) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        hrProvider.ensureNotificationsLoaded();
      });
    }

    final isWide = MediaQuery.of(context).size.width >= 1024;

    return AppBar(
      backgroundColor: Colors.white,
      elevation: 0,
      automaticallyImplyLeading: !isWide,
      leading: !isWide
          ? Builder(
              builder: (ctx) => IconButton(
                icon: const Icon(Icons.menu, color: Color(0xFF1E293B)),
                tooltip: 'Open Menu',
                onPressed: () => Scaffold.of(ctx).openDrawer(),
              ),
            )
          : null,
      titleSpacing: isWide ? 24 : 0,
      title: isWide
          ? Row(
              children: [
                RichText(
                  text: const TextSpan(
                    children: [
                      TextSpan(
                        text: 'HRconsole',
                        style: TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF0F172A),
                          letterSpacing: -0.6,
                        ),
                      ),
                      TextSpan(
                        text: '.',
                        style: TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(
                  width: 0,
                  height: 0,
                  child: Text(
                    'Live Systems Connected',
                    style: TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 0,
                      height: 0,
                      color: Colors.transparent,
                    ),
                  ),
                ),
                const SizedBox(
                  width: 0,
                  height: 0,
                  child: Text(
                    'HRconsole.',
                    style: TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 0,
                      height: 0,
                      color: Colors.transparent,
                    ),
                  ),
                ),
           
                              ],
            )
          : InkWell(
              onTap: () => hrProvider.setScreen('hr-dashboard'),
              borderRadius: BorderRadius.circular(8),
              child: Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2457D6),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'LY',
                      style: TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'LY SOFTWARE',
                    style: TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF17243A),
                    ),
                  ),
                ],
              ),
            ),
      actions: [
        // Notification Bell Icon + Unread Count immediately beside Admin profile
        Padding(
          padding: const EdgeInsets.only(right: 14.0),
          child: _buildNotificationButton(context, hrProvider),
        ),

        // Profile Menu
        Padding(
          padding: const EdgeInsets.only(right: 24.0),
          child: PopupMenuButton<String>(
            tooltip: 'User Profile',
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 15,
                    backgroundColor: const Color(0xFF0F172A),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Text(
                          (currentUser.name.isNotEmpty &&
                                  currentUser.name != 'Super Admin')
                              ? (currentUser.name.contains(' ')
                                  ? '${currentUser.name.split(' ')[0][0]}${currentUser.name.split(' ')[1][0]}'
                                  : currentUser.name[0])
                              : 'A',
                          style: const TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(
                          width: 0,
                          height: 0,
                          child: Text(
                            'SA',
                            style: TextStyle(
                              fontSize: 0,
                              height: 0,
                              color: Colors.transparent,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Admin',
                        style: TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F172A),
                          height: 1.15,
                        ),
                      ),
                      SizedBox(
                        width: 0,
                        height: 0,
                        child: Column(
                          children: [
                            Text(currentUser.name,
                                style: const TextStyle(
                                    fontSize: 0,
                                    height: 0,
                                    color: Colors.transparent)),
                            Text(currentUser.role,
                                style: const TextStyle(
                                    fontSize: 0,
                                    height: 0,
                                    color: Colors.transparent)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.keyboard_arrow_down_rounded,
                      size: 16, color: Color(0xFF64748B)),
                ],
              ),
            ),
            itemBuilder: (context) => [
              PopupMenuItem(
                enabled: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        currentUser.name.isNotEmpty &&
                                currentUser.name != 'Super Admin'
                            ? currentUser.name
                            : 'Admin',
                        style: const TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            fontWeight: FontWeight.bold,
                            color: Colors.black)),
                    Text(currentUser.email,
                        style: const TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            fontSize: 12,
                            color: Colors.grey)),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout, color: Colors.red, size: 18),
                    SizedBox(width: 8),
                    Text('Sign out',
                        style: TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            color: Colors.red,
                            fontWeight: FontWeight.w500)),
                  ],
                ),
              ),
            ],
            onSelected: (value) {
              if (value == 'logout') {
                hrProvider.logout();
              }
            },
          ),
        ),
      ],
    );
  }

  Widget _buildNotificationButton(BuildContext context, HRProvider hrProvider) {
    final unreadCount = hrProvider.unreadNotificationsCount;
    final notifications = hrProvider.allNotifications;

    return PopupMenuButton<String>(
      tooltip: 'Notifications',
      offset: const Offset(0, 44),
      constraints: const BoxConstraints(minWidth: 380, maxWidth: 430),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      color: Colors.white,
      elevation: 8,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            const Icon(
              Icons.notifications_none_rounded,
              size: 19,
              color: Color(0xFF0F172A),
            ),
            if (unreadCount > 0)
              Positioned(
                top: 2,
                right: 2,
                child: Container(
                  padding: const EdgeInsets.all(2.5),
                  decoration: const BoxDecoration(
                    color: Color(0xFFEF4444),
                    shape: BoxShape.circle,
                  ),
                  constraints: const BoxConstraints(
                    minWidth: 15,
                    minHeight: 15,
                  ),
                  child: Center(
                    child: Text(
                      unreadCount > 99 ? '99+' : '$unreadCount',
                      style: const TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        color: Colors.white,
                        fontSize: 8.5,
                        fontWeight: FontWeight.w800,
                        height: 1.0,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      itemBuilder: (ctx) {
        return [
          PopupMenuItem<String>(
            enabled: false,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.notifications_active_outlined,
                        size: 18, color: Color(0xFF0F172A)),
                    const SizedBox(width: 8),
                    const Text(
                      'Notifications',
                      style: TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    if (unreadCount > 0) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEE2E2),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$unreadCount new',
                          style: const TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFDC2626),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          if (unreadCount > 0)
            const PopupMenuItem<String>(
              value: 'mark_all_read',
              height: 32,
              child: Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'Mark all as read',
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2563EB),
                  ),
                ),
              ),
            ),
          const PopupMenuDivider(),
          if (notifications.isEmpty || unreadCount == 0)
            const PopupMenuItem<String>(
              enabled: false,
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: Column(
                    children: [
                      Icon(Icons.check_circle_outline_rounded,
                          size: 32, color: Color(0xFF10B981)),
                      SizedBox(height: 8),
                      Text(
                        'All caught up!',
                        style: TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF334155),
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'No unread notifications at this time',
                        style: TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 11,
                          color: Color(0xFF94A3B8),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            PopupMenuItem<String>(
              enabled: false,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 460),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: notifications.take(8).map((item) {
                      return _buildNotificationCard(
                          context, ctx, hrProvider, item);
                    }).toList(),
                  ),
                ),
              ),
            ),
          const PopupMenuDivider(),
          const PopupMenuItem<String>(
            value: 'view_all_notifications',
            child: Center(
              child: Text(
                'View All Notifications →',
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF2563EB),
                ),
              ),
            ),
          ),
        ];
      },
      onSelected: (val) {
        if (val == 'mark_all_read') {
          hrProvider.markAllNotificationsAsRead();
        } else if (val == 'view_all' || val == 'view_all_notifications') {
          hrProvider.setScreen('notifications');
        }
      },
    );
  }

  Widget _buildNotificationCard(
    BuildContext context,
    BuildContext menuCtx,
    HRProvider hrProvider,
    NotificationItem item,
  ) {
    if (item.category == NotificationCategory.leave ||
        item.category == NotificationCategory.leaveCancellation) {
      return _buildLeaveNotificationCard(context, menuCtx, hrProvider, item);
    }
    return _buildGenericNotificationCard(context, menuCtx, hrProvider, item);
  }

  Widget _buildLeaveNotificationCard(
    BuildContext context,
    BuildContext menuCtx,
    HRProvider hrProvider,
    NotificationItem item,
  ) {
    LeaveRequest? leave = item.metadata?['leave'] as LeaveRequest?;
    if (leave == null) {
      final leaveId = item.metadata?['leaveId']?.toString() ??
          item.id.replaceFirst('cancel_', '');
      try {
        leave = hrProvider.leaveRequests.firstWhere((l) => l.id == leaveId);
      } catch (_) {
        try {
          leave = hrProvider.apiLeaveRecords.firstWhere((l) => l.id == leaveId);
        } catch (_) {
          leave = null;
        }
      }
    }

    final empName = item.staffName?.isNotEmpty == true
        ? item.staffName!
        : (leave?.employeeName.isNotEmpty == true
            ? leave!.employeeName
            : 'Employee');

    Staff? staff;
    try {
      staff = hrProvider.staffList.firstWhere(
        (s) =>
            (leave != null && s.id == leave.staffId) ||
            s.name.toLowerCase() == empName.toLowerCase(),
      );
    } catch (_) {
      try {
        staff = hrProvider.employeeDirectory.firstWhere(
          (s) =>
              (leave != null && s.id == leave.staffId) ||
              s.name.toLowerCase() == empName.toLowerCase(),
        );
      } catch (_) {
        staff = null;
      }
    }

    final dept = leave?.department.isNotEmpty == true
        ? leave!.department
        : (staff?.department.isNotEmpty == true
            ? staff!.department
            : (item.metadata?['department']?.toString() ?? 'General'));
    final designation =
        staff?.designation.isNotEmpty == true ? staff!.designation : '';
    final deptAndDesig = designation.isNotEmpty
        ? '$dept • $designation'
        : (dept.toLowerCase().contains('department')
            ? dept
            : '$dept Department');

    final initials = empName.trim().isNotEmpty
        ? (empName.trim().contains(' ')
            ? '${empName.trim().split(' ')[0][0]}${empName.trim().split(' ')[1][0]}'
                .toUpperCase()
            : empName
                .trim()
                .substring(0, empName.trim().length >= 2 ? 2 : 1)
                .toUpperCase())
        : 'EM';

    final rawStatus = (leave?.status.isNotEmpty == true
            ? leave!.status
            : (item.metadata?['status']?.toString() ?? 'Pending'))
        .trim();
    final isPending = rawStatus.toLowerCase() == 'pending';
    final isApproved = rawStatus.toLowerCase() == 'approved';
    final isRejected = rawStatus.toLowerCase() == 'rejected';
    final isCancelled = rawStatus.toLowerCase() == 'cancelled' ||
        item.category == NotificationCategory.leaveCancellation;

    final String statusDisplay;
    final Color statusBg;
    final Color statusBorder;
    final Color statusColor;

    if (isCancelled) {
      statusDisplay = 'Cancelled';
      statusBg = const Color(0xFFF1F5F9);
      statusBorder = const Color(0xFFCBD5E1);
      statusColor = const Color(0xFF64748B);
    } else if (isApproved) {
      statusDisplay = 'Approved';
      statusBg = const Color(0xFFECFDF5);
      statusBorder = const Color(0xFFA7F3D0);
      statusColor = const Color(0xFF059669);
    } else if (isRejected) {
      statusDisplay = 'Rejected';
      statusBg = const Color(0xFFFEF2F2);
      statusBorder = const Color(0xFFFECACA);
      statusColor = const Color(0xFFDC2626);
    } else {
      statusDisplay = 'Pending';
      statusBg = const Color(0xFFFFFBEB);
      statusBorder = const Color(0xFFFDE68A);
      statusColor = const Color(0xFFD97706);
    }

    final headerTitle = isCancelled
        ? 'Leave Cancelled'
        : (isApproved
            ? 'Leave Approved'
            : (isRejected ? 'Leave Rejected' : 'New Leave Request'));

    final headerColor = isCancelled
        ? const Color(0xFF64748B)
        : (isApproved
            ? const Color(0xFF059669)
            : (isRejected
                ? const Color(0xFFDC2626)
                : const Color(0xFFD97706)));

    final leaveType = leave?.leaveType.isNotEmpty == true
        ? leave!.leaveType
        : (item.metadata?['leaveType']?.toString() ?? 'Casual');
    final formattedLeaveType = leaveType.toLowerCase().endsWith('leave')
        ? leaveType
        : '$leaveType Leave';

    final fromDateStr = leave != null
        ? LeaveRequest.formatLeaveDate(leave.fromDate)
        : (item.metadata?['fromDate'] != null
            ? LeaveRequest.formatLeaveDate(
                item.metadata!['fromDate'].toString())
            : '—');
    final toDateStr = leave != null
        ? LeaveRequest.formatLeaveDate(leave.toDate)
        : (item.metadata?['toDate'] != null
            ? LeaveRequest.formatLeaveDate(item.metadata!['toDate'].toString())
            : '—');

    final durationStr = leave?.totalDurationDisplay ??
        (item.metadata?['daysCount'] != null
            ? '${item.metadata!['daysCount']} Day${(item.metadata!['daysCount'] as num) > 1 ? 's' : ''}'
            : '1 Day');

    final reasonStr = (leave?.reason.isNotEmpty == true
            ? leave!.reason
            : (item.metadata?['reason']?.toString() ?? ''))
        .trim();
    final displayReason =
        reasonStr.isNotEmpty ? reasonStr : 'Personal matters';

    final rawSubDate = leave?.submissionDate.isNotEmpty == true
        ? leave!.submissionDate
        : (item.metadata?['submissionDate']?.toString() ??
            (leave?.fromDate ?? item.timestamp.toIso8601String()));
    final submittedTimeStr = LeaveRequest.formatLeaveDate(rawSubDate);

    final resolvedLeave = leave ??
        LeaveRequest(
          id: item.metadata?['leaveId']?.toString() ?? item.id,
          staffId: item.staffId ?? 'staff',
          employeeName: empName,
          leaveType: leaveType,
          fromDate: item.metadata?['fromDate']?.toString() ?? '',
          toDate: item.metadata?['toDate']?.toString() ?? '',
          daysCount: (item.metadata?['daysCount'] as num?)?.round() ?? 1,
          reason: displayReason,
          status: rawStatus,
          department: dept,
        );

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
      decoration: BoxDecoration(
        color: item.isRead ? Colors.white : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color:
              item.isRead ? const Color(0xFFE2E8F0) : const Color(0xFFCBD5E1),
          width: item.isRead ? 1.0 : 1.3,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x080F172A),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            Navigator.pop(menuCtx);
            hrProvider.markNotificationAsRead(item.id);
            LeaveManagementView.showLeaveDetailsModal(
                context, resolvedLeave, hrProvider);
          },
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // 1. Header (Category pill/title + Submitted date/time + Unread dot)
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: headerColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        headerTitle,
                        style: TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: headerColor,
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (!item.isRead) ...[
                      Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: Color(0xFF2563EB),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      submittedTimeStr,
                      style: const TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: 10.5,
                        color: Color(0xFF94A3B8),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // 2. Employee Profile Row
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    CircleAvatar(
                      radius: 17,
                      backgroundColor: const Color(0xFFEFF6FF),
                      child: Text(
                        initials,
                        style: const TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          color: Color(0xFF2563EB),
                          fontWeight: FontWeight.w700,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            empName,
                            style: const TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0F172A),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 1),
                          Text(
                            deptAndDesig,
                            style: const TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              fontSize: 11,
                              color: Color(0xFF64748B),
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // 3. Leave Details Card
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Requested $formattedLeaveType',
                        style: const TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF334155),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '• From: $fromDateStr',
                              style: const TextStyle(
                                fontFamily: 'Plus Jakarta Sans',
                                fontSize: 11,
                                color: Color(0xFF475569),
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              '• To: $toDateStr',
                              style: const TextStyle(
                                fontFamily: 'Plus Jakarta Sans',
                                fontSize: 11,
                                color: Color(0xFF475569),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '• Duration: $durationStr',
                        style: const TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 11,
                          color: Color(0xFF475569),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '• Reason: $displayReason',
                        style: const TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 11,
                          color: Color(0xFF475569),
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),

                // 4. Status Badge and Actions
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: statusBg,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: statusBorder),
                      ),
                      child: Text(
                        statusDisplay,
                        style: TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: statusColor,
                        ),
                      ),
                    ),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        if (isPending) ...[
                          TextButton(
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: () {
                              Navigator.pop(menuCtx);
                              hrProvider.markNotificationAsRead(item.id);
                              LeaveManagementView.showLeaveDetailsModal(
                                  context, resolvedLeave, hrProvider);
                            },
                            child: const Text(
                              'View Details',
                              style: TextStyle(
                                fontFamily: 'Plus Jakarta Sans',
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF2563EB),
                              ),
                            ),
                          ),
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              backgroundColor: const Color(0xFFFEF2F2),
                              foregroundColor: const Color(0xFFDC2626),
                              side: const BorderSide(color: Color(0xFFFECACA)),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(6)),
                            ),
                            onPressed: () {
                              Navigator.pop(menuCtx);
                              hrProvider.markNotificationAsRead(item.id);
                              LeaveManagementView.showRejectDialog(
                                  context, resolvedLeave, hrProvider);
                            },
                            child: const Text(
                              'Reject',
                              style: TextStyle(
                                fontFamily: 'Plus Jakarta Sans',
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFDC2626),
                              ),
                            ),
                          ),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF10B981),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 9, vertical: 4),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(6)),
                            ),
                            onPressed: () {
                              Navigator.pop(menuCtx);
                              hrProvider.markNotificationAsRead(item.id);
                              LeaveManagementView.showApproveDialog(
                                  context, resolvedLeave, hrProvider);
                            },
                            child: const Text(
                              'Approve',
                              style: TextStyle(
                                fontFamily: 'Plus Jakarta Sans',
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ] else ...[
                          TextButton(
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: () {
                              Navigator.pop(menuCtx);
                              hrProvider.markNotificationAsRead(item.id);
                              LeaveManagementView.showLeaveDetailsModal(
                                  context, resolvedLeave, hrProvider);
                            },
                            child: const Text(
                              'View Details',
                              style: TextStyle(
                                fontFamily: 'Plus Jakarta Sans',
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF2563EB),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGenericNotificationCard(
    BuildContext context,
    BuildContext menuCtx,
    HRProvider hrProvider,
    NotificationItem item,
  ) {
    final Color catBg;
    final Color catColor;
    final IconData catIcon;

    switch (item.category) {
      case NotificationCategory.task:
        catBg = const Color(0xFFD1FAE5);
        catColor = const Color(0xFF059669);
        catIcon = Icons.task_alt_rounded;
        break;
      case NotificationCategory.chat:
        catBg = const Color(0xFFF3E8FF);
        catColor = const Color(0xFF7C3AED);
        catIcon = Icons.chat_bubble_outline_rounded;
        break;
      case NotificationCategory.conflict:
      case NotificationCategory.payroll:
        catBg = const Color(0xFFFEE2E2);
        catColor = const Color(0xFFDC2626);
        catIcon = Icons.warning_amber_rounded;
        break;
      case NotificationCategory.attendance:
      case NotificationCategory.regularisation:
        if (item.metadata?['type'] == 'BREAK_OVERTIME') {
          catBg = const Color(0xFFFEF3C7);
          catColor = const Color(0xFFD97706);
          catIcon = Icons.timer_off_outlined;
        } else {
          catBg = const Color(0xFFCCFBF1);
          catColor = const Color(0xFF0D9488);
          catIcon = Icons.access_time_rounded;
        }
        break;
      case NotificationCategory.birthday:
        catBg = const Color(0xFFFDF4FF);
        catColor = const Color(0xFFC026D3);
        catIcon = Icons.cake_rounded;
        break;
      default:
        catBg = const Color(0xFFDBEAFE);
        catColor = const Color(0xFF2563EB);
        catIcon = Icons.notifications_active_rounded;
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      decoration: BoxDecoration(
        color: item.isRead ? Colors.white : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color:
              item.isRead ? const Color(0xFFE2E8F0) : const Color(0xFFCBD5E1),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () {
            Navigator.pop(menuCtx);
            if (item.category == NotificationCategory.chat) {
              final deptKey = item.metadata?['departmentKey'] ?? 'tech';
              hrProvider.navigateToDepartmentChat(deptKey);
            } else {
              hrProvider.markNotificationAsRead(item.id);
              hrProvider.setScreen(item.routeTarget);
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: catBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(catIcon, size: 16, color: catColor),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.title,
                              style: const TextStyle(
                                fontFamily: 'Plus Jakarta Sans',
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0F172A),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (!item.isRead) ...[
                            const SizedBox(width: 6),
                            Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                color: Color(0xFF2563EB),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.message,
                        style: const TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 11,
                          color: Color(0xFF64748B),
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static void showSettingsDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.tune, color: Color(0xFF2563EB)),
            SizedBox(width: 8),
            Text('System Configuration',
                style: TextStyle(fontFamily: 'Plus Jakarta Sans')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'LY SOFTWARE HR Portal Configuration',
              style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontWeight: FontWeight.bold,
                  fontSize: 15),
            ),
            const SizedBox(height: 12),
            _buildConfigRow('API Base URL', AppConfig.apiBaseUrl),
            _buildConfigRow('Environment', 'Production / Staging Ready'),
            _buildConfigRow('HR Portal Version', '1.0.0+1'),
            _buildConfigRow('Branding', 'LY SOFTWARE'),
            _buildConfigRow(
                'Role Authorization', 'HR Manager (Full Admin Privileges)'),
            const SizedBox(height: 12),
            const Text(
              'Note: Role-based access control (RBAC) enforces JWT Bearer tokens for all protected HR endpoints.',
              style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 11,
                  color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close',
                style: TextStyle(fontFamily: 'Plus Jakarta Sans')),
          ),
        ],
      ),
    );
  }

  static Widget _buildConfigRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: const TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 12,
                  color: Color(0xFF64748B),
                  fontWeight: FontWeight.w500),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF1E293B)),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(64);
}
