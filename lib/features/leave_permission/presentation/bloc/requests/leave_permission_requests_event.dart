/// Hal-hal yang bisa terjadi pada tab Status Leave Permission.
sealed class LeavePermissionRequestsEvent {
  const LeavePermissionRequestsEvent();
}

/// Muat riwayat pengajuan: saat layar dibuka, tombol "Try again", dan setelah
/// pengajuan dikirim, diedit, atau dirilis.
class LeavePermissionRequestsLoaded extends LeavePermissionRequestsEvent {
  const LeavePermissionRequestsLoaded();
}
