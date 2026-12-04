import 'package:socket_io_client/socket_io_client.dart' as io;
import '../core/config.dart';
import '../core/department_helper.dart';
import '../models/hr_models.dart';
import 'api_service.dart';

/// Service managing real-time Socket.IO bidirectional connection for Department Chat.
class ChatSocketService {
  static final ChatSocketService _instance = ChatSocketService._internal();
  factory ChatSocketService() => _instance;
  ChatSocketService._internal();

  io.Socket? _socket;
  String? _connectedUrl;
  String? _currentDepartmentKey;
  bool _isConnected = false;
  DateTime? _lastDisconnectTime;
  bool isTestMode = false;

  final List<void Function(ChatMessage message)> _messageListeners = [];
  final List<
          void Function(
              String messageId, bool deletedForEveryone, String? departmentKey)>
      _deleteListeners = [];
  final List<void Function(String deptKey)> _reconnectListeners = [];
  final List<void Function(bool isConnected)> _connectionListeners = [];
  final List<void Function(Map<String, dynamic> data)> _leaveAppliedListeners = [];
  final List<void Function(Map<String, dynamic> data)> _leaveCancelledListeners = [];
  final List<void Function(Map<String, dynamic> data)> _taskCompletedListeners = [];
  final List<void Function(Map<String, dynamic> data)> _breakOvertimeListeners = [];
  final List<void Function(Map<String, dynamic> data)> _shiftUpdatedListeners = [];
  final List<void Function(Map<String, dynamic> data)> _attendanceUpdatedListeners = [];
  final List<void Function()> _anyReconnectListeners = [];

  bool get isConnected => _isConnected;
  String? get currentDepartmentKey => _currentDepartmentKey;

  /// Initialize and connect the socket using the current authenticated token.
  void connect({String? token, String? baseUrl}) {
    if (isTestMode) {
      _isConnected = true;
      _notifyConnectionStatus(true);
      return;
    }

    final effectiveToken = token ?? ApiService.token;
    final effectiveUrl = baseUrl ?? AppConfig.apiBaseUrl;

    if (effectiveToken == null || effectiveToken.isEmpty) {
      return;
    }

    // If socket exists and already connected with the same url, return
    if (_socket != null && _socket!.connected && _connectedUrl == effectiveUrl) {
      return;
    }

    // Clean up previous socket if any
    disposeSocket();
    _connectedUrl = effectiveUrl;

    try {
      final opts = io.OptionBuilder()
          .setTransports(['websocket', 'polling'])
          .setAuth({'token': effectiveToken})
          .setExtraHeaders({'Authorization': 'Bearer $effectiveToken'})
          .enableAutoConnect()
          .enableReconnection()
          .setReconnectionAttempts(10)
          .setReconnectionDelay(1000)
          .setTimeout(10000)
          .build();

      _socket = io.io(effectiveUrl, opts);

      _socket!.onConnect((_) {
        _isConnected = true;
        _notifyConnectionStatus(true);

        // Join global HR notifications room if authenticated user has HR/Admin role
        if (!ApiService.isStaffRole && _socket != null && _socket!.connected) {
          _socket!.emit('join_hr_notifications', {});
        }

        // Rejoin active department room upon connect / reconnect
        if (_currentDepartmentKey != null &&
            _currentDepartmentKey!.isNotEmpty) {
          _emitJoinDepartment(_currentDepartmentKey!);
        }

        // If previously disconnected, notify listeners to fetch missed messages & shift state
        if (_lastDisconnectTime != null) {
          if (_currentDepartmentKey != null) {
            final dept = _currentDepartmentKey!;
            for (final listener in List.of(_reconnectListeners)) {
              try {
                listener(dept);
              } catch (_) {}
            }
          }
          for (final listener in List.of(_anyReconnectListeners)) {
            try {
              listener();
            } catch (_) {}
          }
        }
        _lastDisconnectTime = null;
      });

      _socket!.onDisconnect((_) {
        _isConnected = false;
        _lastDisconnectTime = DateTime.now();
        _notifyConnectionStatus(false);
      });

      _socket!.onConnectError((err) {
        _isConnected = false;
        _notifyConnectionStatus(false);
      });

      // Handle server events
      _socket!.on('new_message', (data) => _handleIncomingMessage(data));
      _socket!.on('message_received', (data) => _handleIncomingMessage(data));
      _socket!.on('message_deleted', (data) => _handleMessageDeleted(data));
      _socket!.on('leave_applied', (data) => _handleLeaveApplied(data));
      _socket!.on('leave_cancelled', (data) => _handleLeaveCancelled(data));
      _socket!.on('task_completed', (data) => _handleTaskCompleted(data));
      _socket!.on('break_overtime', (data) => _handleBreakOvertime(data));
      _socket!.on('shift_updated', (data) => _handleShiftUpdated(data));
      _socket!.on('attendance_updated', (data) => _handleAttendanceUpdated(data));
    } catch (_) {
      _isConnected = false;
      _notifyConnectionStatus(false);
    }
  }

  void _handleIncomingMessage(dynamic data) {
    if (data == null) return;
    try {
      final Map<String, dynamic> json = data is Map<String, dynamic>
          ? data
          : Map<String, dynamic>.from(data as Map);
      final msg = ChatMessage.fromJson(json);

      for (final listener in List.of(_messageListeners)) {
        try {
          listener(msg);
        } catch (_) {}
      }
    } catch (_) {}
  }

  void _handleMessageDeleted(dynamic data) {
    if (data == null) return;
    try {
      final Map<String, dynamic> json = data is Map<String, dynamic>
          ? data
          : Map<String, dynamic>.from(data as Map);
      final messageId =
          json['messageId']?.toString() ?? json['id']?.toString() ?? '';
      final deletedForEveryone = json['deletedForEveryone'] == true;
      final departmentKey = json['departmentKey']?.toString();

      if (messageId.isNotEmpty) {
        for (final listener in List.of(_deleteListeners)) {
          try {
            listener(messageId, deletedForEveryone, departmentKey);
          } catch (_) {}
        }
      }
    } catch (_) {}
  }

  void _handleLeaveApplied(dynamic data) {
    if (data == null) return;
    try {
      final Map<String, dynamic> json = data is Map<String, dynamic>
          ? data
          : Map<String, dynamic>.from(data as Map);
      for (final listener in List.of(_leaveAppliedListeners)) {
        try {
          listener(json);
        } catch (_) {}
      }
    } catch (_) {}
  }

  void _handleLeaveCancelled(dynamic data) {
    if (data == null) return;
    try {
      final Map<String, dynamic> json = data is Map<String, dynamic>
          ? data
          : Map<String, dynamic>.from(data as Map);
      for (final listener in List.of(_leaveCancelledListeners)) {
        try {
          listener(json);
        } catch (_) {}
      }
    } catch (_) {}
  }

  void _handleTaskCompleted(dynamic data) {
    if (data == null) return;
    try {
      final Map<String, dynamic> json = data is Map<String, dynamic>
          ? data
          : Map<String, dynamic>.from(data as Map);
      for (final listener in List.of(_taskCompletedListeners)) {
        try {
          listener(json);
        } catch (_) {}
      }
    } catch (_) {}
  }

  void _handleBreakOvertime(dynamic data) {
    if (data == null) return;
    try {
      final Map<String, dynamic> json = data is Map<String, dynamic>
          ? data
          : Map<String, dynamic>.from(data as Map);
      for (final listener in List.of(_breakOvertimeListeners)) {
        try {
          listener(json);
        } catch (_) {}
      }
    } catch (_) {}
  }

  void _handleShiftUpdated(dynamic data) {
    if (data == null) return;
    try {
      final Map<String, dynamic> json = data is Map<String, dynamic>
          ? data
          : Map<String, dynamic>.from(data as Map);
      for (final listener in List.of(_shiftUpdatedListeners)) {
        try {
          listener(json);
        } catch (_) {}
      }
    } catch (_) {}
  }

  void _handleAttendanceUpdated(dynamic data) {
    if (data == null) return;
    try {
      final Map<String, dynamic> json = data is Map<String, dynamic>
          ? data
          : Map<String, dynamic>.from(data as Map);
      for (final listener in List.of(_attendanceUpdatedListeners)) {
        try {
          listener(json);
        } catch (_) {}
      }
    } catch (_) {}
  }

  void _notifyConnectionStatus(bool connected) {
    for (final listener in List.of(_connectionListeners)) {
      try {
        listener(connected);
      } catch (_) {}
    }
  }

  /// Subscribes to the canonical department room on the backend.
  void joinDepartment(String deptKey) {
    final canonicalKey = DepartmentHelper.normalize(deptKey);
    if (canonicalKey.isEmpty) return;

    if (_currentDepartmentKey != null &&
        _currentDepartmentKey != canonicalKey) {
      leaveDepartment();
    }

    _currentDepartmentKey = canonicalKey;

    if (_socket == null || !_socket!.connected) {
      connect();
    } else {
      _emitJoinDepartment(canonicalKey);
    }
  }

  void _emitJoinDepartment(String canonicalKey) {
    if (isTestMode) return;
    if (_socket != null && _socket!.connected) {
      _socket!.emit('join_department', {'departmentKey': canonicalKey});
    }
  }

  /// Leaves the current department room.
  void leaveDepartment() {
    if (_currentDepartmentKey != null) {
      if (!isTestMode && _socket != null && _socket!.connected) {
        _socket!
            .emit('leave_department', {'departmentKey': _currentDepartmentKey});
      }
      _currentDepartmentKey = null;
    }
  }

  // --- Test Simulation Methods ---

  void emitTestIncomingMessage(ChatMessage msg) {
    for (final listener in List.of(_messageListeners)) {
      try {
        listener(msg);
      } catch (_) {}
    }
  }

  void emitTestMessageDeleted(
    String messageId,
    bool deletedForEveryone, {
    String? departmentKey,
  }) {
    for (final listener in List.of(_deleteListeners)) {
      try {
        listener(messageId, deletedForEveryone, departmentKey);
      } catch (_) {}
    }
  }

  void emitTestReconnect(String deptKey) {
    for (final listener in List.of(_reconnectListeners)) {
      try {
        listener(deptKey);
      } catch (_) {}
    }
  }

  void emitTestLeaveApplied(Map<String, dynamic> data) {
    _handleLeaveApplied(data);
  }

  void emitTestLeaveCancelled(Map<String, dynamic> data) {
    _handleLeaveCancelled(data);
  }

  void emitTestTaskCompleted(Map<String, dynamic> data) {
    _handleTaskCompleted(data);
  }

  void emitTestBreakOvertime(Map<String, dynamic> data) {
    _handleBreakOvertime(data);
  }

  void emitTestShiftUpdated(Map<String, dynamic> data) {
    _handleShiftUpdated(data);
  }

  void emitTestAttendanceUpdated(Map<String, dynamic> data) {
    _handleAttendanceUpdated(data);
  }

  // Listener registrations

  void Function() addMessageListener(
      void Function(ChatMessage message) listener) {
    _messageListeners.add(listener);
    return () => _messageListeners.remove(listener);
  }

  void Function() addDeleteListener(
      void Function(
              String messageId, bool deletedForEveryone, String? departmentKey)
          listener) {
    _deleteListeners.add(listener);
    return () => _deleteListeners.remove(listener);
  }

  void Function() addReconnectListener(void Function(String deptKey) listener) {
    _reconnectListeners.add(listener);
    return () => _reconnectListeners.remove(listener);
  }

  void Function() addConnectionListener(
      void Function(bool isConnected) listener) {
    _connectionListeners.add(listener);
    return () => _connectionListeners.remove(listener);
  }

  void Function() addLeaveAppliedListener(
      void Function(Map<String, dynamic> data) listener) {
    _leaveAppliedListeners.add(listener);
    return () => _leaveAppliedListeners.remove(listener);
  }

  void Function() addLeaveCancelledListener(
      void Function(Map<String, dynamic> data) listener) {
    _leaveCancelledListeners.add(listener);
    return () => _leaveCancelledListeners.remove(listener);
  }

  void Function() addTaskCompletedListener(
      void Function(Map<String, dynamic> data) listener) {
    _taskCompletedListeners.add(listener);
    return () => _taskCompletedListeners.remove(listener);
  }

  void Function() addBreakOvertimeListener(
      void Function(Map<String, dynamic> data) listener) {
    _breakOvertimeListeners.add(listener);
    return () => _breakOvertimeListeners.remove(listener);
  }

  void Function() addShiftUpdatedListener(
      void Function(Map<String, dynamic> data) listener) {
    _shiftUpdatedListeners.add(listener);
    return () => _shiftUpdatedListeners.remove(listener);
  }

  void Function() addAttendanceUpdatedListener(
      void Function(Map<String, dynamic> data) listener) {
    _attendanceUpdatedListeners.add(listener);
    return () => _attendanceUpdatedListeners.remove(listener);
  }

  void Function() addAnyReconnectListener(void Function() listener) {
    _anyReconnectListeners.add(listener);
    return () => _anyReconnectListeners.remove(listener);
  }

  /// Clean up listeners and disconnect socket.
  void disposeSocket() {
    leaveDepartment();
    if (_socket != null) {
      try {
        _socket!.off('new_message');
        _socket!.off('message_received');
        _socket!.off('message_deleted');
        _socket!.off('leave_applied');
        _socket!.off('leave_cancelled');
        _socket!.off('task_completed');
        _socket!.off('break_overtime');
        _socket!.off('shift_updated');
        _socket!.off('attendance_updated');
        _socket!.disconnect();
        _socket!.dispose();
      } catch (_) {}
      _socket = null;
    }
    _isConnected = false;
    _connectedUrl = null;
  }
}
