import '../../../domain/leave_permission_entry.dart';

enum LeavePermissionRequestsStatus { initial, loading, success, failure }

/// Keadaan tab Status: riwayat pengajuan Leave Permission.
class LeavePermissionRequestsState {
  const LeavePermissionRequestsState({
    this.status = LeavePermissionRequestsStatus.initial,
    this.requests = const [],
    this.errorMessage,
  });

  final LeavePermissionRequestsStatus status;
  final List<LeavePermissionEntry> requests;
  final String? errorMessage;
}
