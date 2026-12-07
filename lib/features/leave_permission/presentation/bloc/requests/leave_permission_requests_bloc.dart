import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/logging/app_logger.dart';
import '../../../data/leave_permission_repository.dart';
import 'leave_permission_requests_event.dart';
import 'leave_permission_requests_state.dart';

/// Memuat riwayat pengajuan Leave Permission untuk tab Status.
class LeavePermissionRequestsBloc
    extends Bloc<LeavePermissionRequestsEvent, LeavePermissionRequestsState> {
  LeavePermissionRequestsBloc({required LeavePermissionRepository repository})
      : _repository = repository,
        super(const LeavePermissionRequestsState()) {
    on<LeavePermissionRequestsLoaded>(_onLoaded);
  }

  final LeavePermissionRepository _repository;

  Future<void> _onLoaded(
    LeavePermissionRequestsLoaded event,
    Emitter<LeavePermissionRequestsState> emit,
  ) async {
    emit(const LeavePermissionRequestsState(
      status: LeavePermissionRequestsStatus.loading,
    ));

    try {
      final requests = await _repository.fetchRequests();

      emit(LeavePermissionRequestsState(
        status: LeavePermissionRequestsStatus.success,
        requests: requests,
      ));
    } catch (e, stack) {
      AppLogger.error('Riwayat Leave Permission gagal dimuat', e, stack);

      emit(const LeavePermissionRequestsState(
        status: LeavePermissionRequestsStatus.failure,
        errorMessage: 'Failed to load leave permissions. Please try again.',
      ));
    }
  }
}
