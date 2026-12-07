import 'package:material_ui/material_ui.dart';

import '../../../../core/logging/app_logger.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_date_field.dart';
import '../../../../core/widgets/app_date_range_field.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/app_time_field.dart';
import '../../../pengajuan/domain/duration_type.dart';
import '../../../pengajuan/presentation/widgets/duration_type_selector.dart';
import '../../domain/leave_category.dart';
import '../../domain/leave_permission_entry.dart';
import '../../domain/leave_permission_format.dart';
import '../../domain/leave_permission_submission.dart';
import 'leave_category_picker.dart';

/// Tab "Submit" — form Leave Permission, padanan form "Leave Permission" di
/// HRIS Web: kategori, durasi, tanggal, dan deskripsi.
///
/// Organization, Employee, dan Department tidak jadi input: otomatis dari
/// sesi login. Document Status/Action diganti dua tombol di bawah.
///
/// Durasi mengikuti form Annual Leave:
/// - Full Day: rentang tanggal (Start Date – End Date) dan total hari.
/// - Half Day: satu tanggal (Leave Date) plus jam mulai dan selesai
///   (checkbox "Ishour" / "Is Below One Day" di web).
///
/// Deskripsi tidak wajib, sama seperti di web.
///
/// Ada dua aksi: "Submit Request" (langsung diajukan) dan "Save as Draft".
/// Keduanya memakai validasi yang sama.
///
/// Bila [editing] diisi, form dipakai untuk mengedit draft: isian terisi dari
/// draft itu, "Submit Request" memakai [LeavePermissionSaveMode.release]
/// (simpan lalu rilis), dan "Update Draft" memakai
/// [LeavePermissionSaveMode.draft].
///
/// Pengiriman dilakukan layar induk lewat [onSubmit]; bila gagal, pesannya
/// tampil di sini dan isian form tetap ada.
class LeavePermissionSubmitTab extends StatefulWidget {
  const LeavePermissionSubmitTab({
    super.key,
    required this.onSubmit,
    this.editing,
  });

  /// Draft yang sedang diedit; null untuk pengajuan baru.
  final LeavePermissionEntry? editing;

  final Future<void> Function(
    LeavePermissionSubmission submission,
    LeavePermissionSaveMode mode,
  ) onSubmit;

  @override
  State<LeavePermissionSubmitTab> createState() =>
      _LeavePermissionSubmitTabState();
}

class _LeavePermissionSubmitTabState extends State<LeavePermissionSubmitTab> {
  final _descriptionCtrl = TextEditingController();

  /// Null sampai pengguna memilih sendiri, supaya tidak ada kategori yang
  /// terpilih diam-diam (dulu otomatis "Cuti Haji").
  LeaveCategory? _category;
  DurationType _durationType = DurationType.full;
  DateTime? _startDate;
  DateTime? _endDate;
  DateTime? _leaveDate;
  TimeOfDay? _startTime;
  TimeOfDay? _endTime;
  String? _error;

  /// Jadi true setelah pengguna pernah menekan Submit/Save; sejak itu isian
  /// yang belum lengkap diberi tanda merah di bawah field-nya.
  bool _submitted = false;

  /// Aksi yang sedang berjalan; null bila tidak ada. Selama terisi, kedua
  /// tombol tidak menerima ketukan baru.
  LeavePermissionSaveMode? _saving;

  @override
  void initState() {
    super.initState();

    final entry = widget.editing;
    if (entry == null) return;

    _category = entry.category;
    _descriptionCtrl.text = entry.description;

    if (entry.isHour) {
      _durationType = DurationType.half;
      _leaveDate = entry.startDate;
      _startTime = entry.startTime;
      _endTime = entry.endTime;
    } else {
      _durationType = DurationType.full;
      _startDate = entry.startDate;
      _endDate = entry.endDate;
    }
  }

  @override
  void dispose() {
    _descriptionCtrl.dispose();
    super.dispose();
  }

  bool get _isEditing => widget.editing != null;

  bool get _isHour => _durationType == DurationType.half;

  Future<void> _save(LeavePermissionSaveMode mode) async {
    if (_saving != null) return;

    FocusScope.of(context).unfocus();

    final description = _descriptionCtrl.text.trim();
    final category = _category;
    final LeavePermissionSubmission submission;

    setState(() => _submitted = true);

    if (_isHour) {
      final date = _leaveDate;
      final from = _startTime;
      final to = _endTime;

      if (category == null || date == null || from == null || to == null) {
        setState(() => _error = 'Please complete all required fields.');
        return;
      }
      if (permissionMinutesOfDay(to) <= permissionMinutesOfDay(from)) {
        setState(() => _error = 'End time must be later than start time.');
        return;
      }

      submission = LeavePermissionSubmission(
        category: category,
        isHour: true,
        startDate: date,
        endDate: date,
        startTime: from,
        endTime: to,
        description: description,
      );
    } else {
      final start = _startDate;
      final end = _endDate;

      if (category == null || start == null || end == null) {
        setState(() => _error = 'Please complete all required fields.');
        return;
      }

      submission = LeavePermissionSubmission(
        category: category,
        isHour: false,
        startDate: start,
        endDate: end,
        description: description,
      );
    }

    setState(() {
      _error = null;
      _saving = mode;
    });

    try {
      await widget.onSubmit(submission, mode);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e, stack) {
      AppLogger.error(
          'Pengajuan Leave Permission gagal dikirim (${mode.name})', e, stack);
      if (mounted) {
        setState(() => _error = mode == LeavePermissionSaveMode.draft
            ? 'Failed to save draft. Please try again.'
            : 'Failed to submit leave permission. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _saving = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final start = _startDate;
    final end = _endDate;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'LEAVE PERMISSION DETAILS',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textMuted,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 14),
                Divider(height: 1, color: AppColors.border),
                const SizedBox(height: 16),
                LeaveCategoryPicker(
                  value: _category,
                  errorText: _submitted && _category == null
                      ? 'Please select a leave category.'
                      : null,
                  onChanged: (value) => setState(() {
                    _category = value;
                    _error = null;
                  }),
                ),
                const SizedBox(height: 16),
                DurationTypeSelector(
                  value: _durationType,
                  onChanged: (value) => setState(() {
                    _durationType = value;
                    _error = null;
                  }),
                ),
                const SizedBox(height: 16),
                if (_isHour) ...[
                  AppDateField(
                    label: 'Leave Date',
                    value: _leaveDate,
                    required: true,
                    onChanged: (value) => setState(() {
                      _leaveDate = value;
                      _error = null;
                    }),
                  ),
                  _FieldError(
                      show: _submitted && _leaveDate == null,
                      message: 'Please choose the leave date.'),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: AppTimeField(
                          label: 'Start Time',
                          value: _startTime,
                          required: true,
                          onChanged: (value) =>
                              setState(() => _startTime = value),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: AppTimeField(
                          label: 'End Time',
                          value: _endTime,
                          required: true,
                          onChanged: (value) =>
                              setState(() => _endTime = value),
                        ),
                      ),
                    ],
                  ),
                  _FieldError(
                    show:
                        _submitted && (_startTime == null || _endTime == null),
                    message: 'Please set both start and end time.',
                  ),
                ] else ...[
                  AppDateRangeField(
                    label: 'Date Range',
                    startDate: _startDate,
                    endDate: _endDate,
                    required: true,
                    onChanged: (from, to) => setState(() {
                      _startDate = from;
                      _endDate = to;
                      _error = null;
                    }),
                  ),
                  _FieldError(
                    show:
                        _submitted && (_startDate == null || _endDate == null),
                    message: 'Please choose the date range.',
                  ),
                  if (start != null && end != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.event_outlined,
                              size: 16, color: AppColors.primaryText),
                          const SizedBox(width: 8),
                          Text(
                            'Total: ${formatPermissionDays(permissionCalendarDays(start, end))}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: 16),
                AppTextField(
                  label: 'Description',
                  controller: _descriptionCtrl,
                  hint: 'Optional, e.g. doctor appointment',
                  minLines: 3,
                  maxLines: 5,
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: TextStyle(fontSize: 12, color: AppColors.rejected),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          _ActionButton(
            label: 'Submit Request',
            filled: true,
            isLoading: _saving == LeavePermissionSaveMode.release,
            enabled: _saving == null,
            onTap: () => _save(LeavePermissionSaveMode.release),
          ),
          const SizedBox(height: 10),
          _ActionButton(
            label: _isEditing ? 'Update Draft' : 'Save as Draft',
            filled: false,
            isLoading: _saving == LeavePermissionSaveMode.draft,
            enabled: _saving == null,
            onTap: () => _save(LeavePermissionSaveMode.draft),
          ),
        ],
      ),
    );
  }
}

/// Pesan error kecil di bawah field; tidak memakan ruang saat [show] false.
class _FieldError extends StatelessWidget {
  const _FieldError({required this.show, required this.message});

  final bool show;
  final String message;

  @override
  Widget build(BuildContext context) {
    if (!show) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        message,
        style: TextStyle(fontSize: 12, color: AppColors.rejected),
      ),
    );
  }
}

/// Tombol aksi form: [filled] untuk aksi utama (Submit Request), outline untuk
/// aksi sekunder (Save as Draft / Update Draft). Sama dengan tombol di form
/// Overtime Request.
class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.filled,
    required this.enabled,
    required this.isLoading,
    required this.onTap,
  });

  final String label;
  final bool filled;
  final bool enabled;
  final bool isLoading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = filled ? Colors.white : AppColors.primaryText;

    return Opacity(
      opacity: enabled || isLoading ? 1 : 0.5,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: filled ? AppColors.primary : AppColors.card,
            borderRadius: BorderRadius.circular(12),
            border: filled
                ? null
                : Border.all(color: AppColors.primaryText, width: 1.5),
          ),
          child: isLoading
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: foreground,
                  ),
                )
              : Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: foreground,
                  ),
                ),
        ),
      ),
    );
  }
}
