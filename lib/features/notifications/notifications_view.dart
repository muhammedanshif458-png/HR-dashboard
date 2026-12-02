import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/hr_provider.dart';
import '../../models/notification_item.dart';
import '../../widgets/header.dart';
import '../../widgets/sidebar.dart';

class NotificationsView extends StatefulWidget {
  const NotificationsView({super.key});

  @override
  State<NotificationsView> createState() => _NotificationsViewState();
}

class _NotificationsViewState extends State<NotificationsView> {
  NotificationCategory _selectedCategory = NotificationCategory.all;
  bool _onlyUnread = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final hrProvider = context.read<HRProvider>();
      if (!hrProvider.isLeavesLoading) {
        hrProvider.ensureNotificationsLoaded();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final hrProvider = context.watch<HRProvider>();
    final allItems = hrProvider.allNotifications;
    final unreadCount = hrProvider.unreadNotificationsCount;

    // Filter items
    final filteredItems = allItems.where((item) {
      if (_onlyUnread && item.isRead) return false;
      if (_selectedCategory == NotificationCategory.all) return true;
      if (_selectedCategory == NotificationCategory.leave) {
        return item.category == NotificationCategory.leave ||
            item.category == NotificationCategory.leaveCancellation;
      }
      if (_selectedCategory == NotificationCategory.task) {
        return item.category == NotificationCategory.task;
      }
      if (_selectedCategory == NotificationCategory.chat) {
        return item.category == NotificationCategory.chat;
      }
      if (_selectedCategory == NotificationCategory.conflict) {
        return item.category == NotificationCategory.conflict ||
            item.category == NotificationCategory.payroll ||
            item.category == NotificationCategory.attendance ||
            item.category == NotificationCategory.regularisation;
      }
      return item.category == _selectedCategory;
    }).toList();

    final leaveCount = allItems.where((n) =>
        n.category == NotificationCategory.leave ||
        n.category == NotificationCategory.leaveCancellation).length;
    final taskCount = allItems.where((n) => n.category == NotificationCategory.task).length;
    final chatCount = allItems.where((n) => n.category == NotificationCategory.chat).length;
    final conflictCount = allItems.where((n) =>
        n.category == NotificationCategory.conflict ||
        n.category == NotificationCategory.payroll ||
        n.category == NotificationCategory.attendance ||
        n.category == NotificationCategory.regularisation).length;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: const Header(),
      drawer: const AppSidebar(isDrawer: true),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 28.0, vertical: 24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Page Header
            _buildPageHeader(context, hrProvider, unreadCount),
            const SizedBox(height: 20),

            // Summary Metric Cards
            _buildMetrics(
              totalCount: allItems.length,
              unreadCount: unreadCount,
              staffRequestsCount: leaveCount,
              tasksAndChatCount: taskCount + chatCount + conflictCount,
            ),
            const SizedBox(height: 24),

            // Filter Tabs & Toggle
            _buildFilterBar(
              totalCount: allItems.length,
              leaveCount: leaveCount,
              taskCount: taskCount,
              chatCount: chatCount,
              conflictCount: conflictCount,
            ),
            const SizedBox(height: 16),

            // Notifications List / Loading / Error / Empty State
            if ((hrProvider.isLeavesLoading ||
                    hrProvider.isNotificationsLoading) &&
                allItems.isEmpty)
              _buildLoadingState()
            else if (hrProvider.leavesError != null && allItems.isEmpty)
              _buildErrorState(context, hrProvider)
            else if (filteredItems.isEmpty)
              _buildEmptyState()
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: filteredItems.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final item = filteredItems[index];
                  return _buildNotificationCard(context, hrProvider, item);
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPageHeader(
      BuildContext context, HRProvider hrProvider, int unreadCount) {
    return LayoutBuilder(builder: (context, constraints) {
      final isNarrow = constraints.maxWidth < 640;

      final titleBlock = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFEEF2F6),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'LY SOFTWARE',
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    color: Color(0xFF334155),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'CENTRALIZED NOTIFICATION CENTER',
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    color: Color(0xFF2563EB),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Notifications',
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Review staff leave requests, attendance corrections, regularisations, task completions, and department chat messages.',
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: Color(0xFF64748B),
            ),
          ),
        ],
      );

      final actionButtons = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (unreadCount > 0) ...[
            OutlinedButton.icon(
              icon: const Icon(Icons.done_all_rounded, size: 16),
              label: const Text('Mark all as read'),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF2563EB),
                side: const BorderSide(color: Color(0xFFBFDBFE)),
                backgroundColor: const Color(0xFFEFF6FF),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                textStyle: const TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              onPressed: () {
                hrProvider.markAllNotificationsAsRead();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('All operational notifications marked as read (chat read state preserved).'),
                    duration: Duration(seconds: 2),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
            ),
            const SizedBox(width: 10),
          ],
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Color(0xFF475569)),
            tooltip: 'Refresh Notifications',
            style: IconButton.styleFrom(
              backgroundColor: Colors.white,
              side: const BorderSide(color: Color(0xFFE2E8F0)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () {
              hrProvider.loadNotifications(forceRefresh: true);
            },
          ),
        ],
      );

      if (isNarrow) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            titleBlock,
            const SizedBox(height: 16),
            actionButtons,
          ],
        );
      }

      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(child: titleBlock),
          const SizedBox(width: 16),
          actionButtons,
        ],
      );
    });
  }

  Widget _buildMetrics({
    required int totalCount,
    required int unreadCount,
    required int staffRequestsCount,
    required int tasksAndChatCount,
  }) {
    return LayoutBuilder(builder: (context, constraints) {
      final width = constraints.maxWidth;
      final int crossAxisCount = width > 900 ? 4 : (width > 550 ? 2 : 1);

      return GridView.count(
        crossAxisCount: crossAxisCount,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisSpacing: 14,
        mainAxisSpacing: 14,
        childAspectRatio: width > 900 ? 2.1 : (width > 550 ? 2.3 : 2.6),
        children: [
          _buildMetricCard(
            title: 'Total Alerts',
            value: '$totalCount',
            subtitle: 'Across all streams',
            icon: Icons.notifications_none_rounded,
            iconColor: const Color(0xFF2563EB),
            iconBg: const Color(0xFFEFF6FF),
          ),
          _buildMetricCard(
            title: 'Unread Alerts',
            value: '$unreadCount',
            subtitle: unreadCount > 0 ? 'Requires attention' : 'All caught up',
            icon: Icons.mark_email_unread_outlined,
            iconColor: unreadCount > 0 ? const Color(0xFFDC2626) : const Color(0xFF10B981),
            iconBg: unreadCount > 0 ? const Color(0xFFFEE2E2) : const Color(0xFFD1FAE5),
          ),
          _buildMetricCard(
            title: 'Staff Requests',
            value: '$staffRequestsCount',
            subtitle: 'Leaves & attendance',
            icon: Icons.assignment_ind_outlined,
            iconColor: const Color(0xFFD97706),
            iconBg: const Color(0xFFFEF3C7),
          ),
          _buildMetricCard(
            title: 'Tasks & Chat',
            value: '$tasksAndChatCount',
            subtitle: 'Work & communication',
            icon: Icons.chat_bubble_outline_rounded,
            iconColor: const Color(0xFF7C3AED),
            iconBg: const Color(0xFFF3E8FF),
          ),
        ],
      );
    });
  }

  Widget _buildMetricCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x050F172A),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF64748B),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 10.5,
                    color: Color(0xFF94A3B8),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterBar({
    required int totalCount,
    required int leaveCount,
    required int taskCount,
    required int chatCount,
    required int conflictCount,
  }) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildFilterChip('All', NotificationCategory.all, totalCount),
              _buildFilterChip('Leaves', NotificationCategory.leave, leaveCount),
              _buildFilterChip('Tasks', NotificationCategory.task, taskCount),
              _buildFilterChip('Chat', NotificationCategory.chat, chatCount),
              _buildFilterChip('Conflicts', NotificationCategory.conflict, conflictCount),
            ],
          ),
          InkWell(
            onTap: () {
              setState(() {
                _onlyUnread = !_onlyUnread;
              });
            },
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Checkbox(
                    value: _onlyUnread,
                    activeColor: const Color(0xFF2563EB),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                    onChanged: (val) {
                      setState(() {
                        _onlyUnread = val ?? false;
                      });
                    },
                  ),
                  const SizedBox(width: 4),
                  const Text(
                    'Unread only',
                    style: TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF334155),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(
      String label, NotificationCategory category, int count) {
    final isSelected = _selectedCategory == category;
    return InkWell(
      onTap: () {
        setState(() {
          _selectedCategory = category;
        });
      },
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? const Color(0xFF0F172A) : const Color(0xFFE2E8F0),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                color: isSelected ? Colors.white : const Color(0xFF475569),
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              decoration: BoxDecoration(
                color: isSelected
                    ? Colors.white.withValues(alpha: 0.2)
                    : const Color(0xFFE2E8F0),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: isSelected ? Colors.white : const Color(0xFF475569),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotificationCard(
      BuildContext context, HRProvider hrProvider, NotificationItem item) {
    final Color categoryColor;
    final Color categoryBg;
    final IconData categoryIcon;
    final String categoryLabel;

    switch (item.category) {
      case NotificationCategory.leave:
        categoryColor = const Color(0xFFD97706);
        categoryBg = const Color(0xFFFEF3C7);
        categoryIcon = Icons.date_range_rounded;
        categoryLabel = 'Leave Request';
        break;
      case NotificationCategory.leaveCancellation:
        categoryColor = const Color(0xFFDC2626);
        categoryBg = const Color(0xFFFEE2E2);
        categoryIcon = Icons.event_busy_rounded;
        categoryLabel = 'Leave Cancelled';
        break;
      case NotificationCategory.attendance:
        categoryColor = const Color(0xFF0D9488);
        categoryBg = const Color(0xFFCCFBF1);
        categoryIcon = Icons.access_time_rounded;
        categoryLabel = 'Attendance Correction';
        break;
      case NotificationCategory.regularisation:
        categoryColor = const Color(0xFF4F46E5);
        categoryBg = const Color(0xFFE0E7FF);
        categoryIcon = Icons.edit_calendar_rounded;
        categoryLabel = 'Regularisation';
        break;
      case NotificationCategory.task:
        categoryColor = const Color(0xFF059669);
        categoryBg = const Color(0xFFD1FAE5);
        categoryIcon = Icons.task_alt_rounded;
        categoryLabel = 'Task Completed';
        break;
      case NotificationCategory.chat:
        categoryColor = const Color(0xFF7C3AED);
        categoryBg = const Color(0xFFF3E8FF);
        categoryIcon = Icons.chat_bubble_outline_rounded;
        categoryLabel = 'Staff Chat';
        break;
      case NotificationCategory.conflict:
        categoryColor = const Color(0xFFE11D48);
        categoryBg = const Color(0xFFFEE2E2);
        categoryIcon = Icons.warning_amber_rounded;
        categoryLabel = 'Conflict';
        break;
      case NotificationCategory.payroll:
        categoryColor = const Color(0xFFE11D48);
        categoryBg = const Color(0xFFFEE2E2);
        categoryIcon = Icons.account_balance_wallet_rounded;
        categoryLabel = 'Payroll Conflict';
        break;
      case NotificationCategory.birthday:
        categoryColor = const Color(0xFFC026D3);
        categoryBg = const Color(0xFFFDF4FF);
        categoryIcon = Icons.cake_rounded;
        categoryLabel = 'Birthday';
        break;
      case NotificationCategory.system:
      default:
        categoryColor = const Color(0xFF2563EB);
        categoryBg = const Color(0xFFDBEAFE);
        categoryIcon = Icons.notifications_active_rounded;
        categoryLabel = 'System';
    }

    final isChat = item.category == NotificationCategory.chat;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: item.isRead ? const Color(0xFFE2E8F0) : const Color(0xFF93C5FD),
          width: item.isRead ? 1.0 : 1.5,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x050F172A),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            if (isChat) {
              final deptKey = item.metadata?['departmentKey'] ?? 'tech';
              hrProvider.navigateToDepartmentChat(deptKey);
            } else {
              hrProvider.markNotificationAsRead(item.id);
              hrProvider.setScreen(item.routeTarget);
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Category Icon
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: categoryBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(categoryIcon, color: categoryColor, size: 20),
                ),
                const SizedBox(width: 14),

                // Content
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: categoryBg,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              categoryLabel,
                              style: TextStyle(
                                fontFamily: 'Plus Jakarta Sans',
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: categoryColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (item.source != null && item.source!.isNotEmpty) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                item.source!,
                                style: const TextStyle(
                                  fontFamily: 'Plus Jakarta Sans',
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          if (!item.isRead) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEF4444),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Text(
                                'NEW',
                                style: TextStyle(
                                  fontFamily: 'Plus Jakarta Sans',
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          const Spacer(),
                          Text(
                            _formatDate(item.timestamp),
                            style: const TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              fontSize: 11,
                              color: Color(0xFF94A3B8),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.title,
                        style: TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 13.5,
                          fontWeight: item.isRead ? FontWeight.w600 : FontWeight.w700,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        item.message,
                        style: const TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF64748B),
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),

                // Action Buttons
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!item.isRead && !isChat)
                      IconButton(
                        icon: const Icon(Icons.check_circle_outline_rounded,
                            size: 18, color: Color(0xFF64748B)),
                        tooltip: 'Mark as read',
                        onPressed: () {
                          hrProvider.markNotificationAsRead(item.id);
                        },
                      ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0F172A),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        textStyle: const TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: () {
                        if (isChat) {
                          final deptKey = item.metadata?['departmentKey'] ?? 'tech';
                          hrProvider.navigateToDepartmentChat(deptKey);
                        } else {
                          hrProvider.markNotificationAsRead(item.id);
                          hrProvider.setScreen(item.routeTarget);
                        }
                      },
                      child: Text(isChat ? 'Open Chat →' : 'Review →'),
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

  Widget _buildLoadingState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(
            strokeWidth: 2.5,
            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF2563EB)),
          ),
          SizedBox(height: 16),
          Text(
            'Loading notifications...',
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(BuildContext context, HRProvider hrProvider) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFCA5A5)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              color: Color(0xFFFEF2F2),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.error_outline_rounded,
              size: 26,
              color: Color(0xFFDC2626),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Failed to load notifications',
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: Color(0xFF991B1B),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            hrProvider.leavesError ??
                'An unexpected error occurred while loading notifications.',
            style: const TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 12.5,
              color: Color(0xFF64748B),
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () => hrProvider.loadLeaves(page: 1),
            icon: const Icon(Icons.refresh, size: 16),
            label: const Text('Try Again'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: Color(0xFFF1F5F9),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.notifications_none_rounded,
              size: 28,
              color: Color(0xFF94A3B8),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'No notifications found',
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1E293B),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'You are completely caught up with all operational events and alerts.',
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 12.5,
              color: Color(0xFF64748B),
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    final day = dt.day;
    final month = months[dt.month - 1];
    final year = dt.year;
    return '$day $month $year';
  }
}
