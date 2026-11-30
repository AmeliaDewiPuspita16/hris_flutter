import 'package:material_ui/material_ui.dart';

import '../../../../core/logging/app_logger.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_date_field.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/app_time_field.dart';
import '../../domain/overtime_format.dart';
import '../../domain/overtime_request_entry.dart';
import '../../domain/overtime_submission.dart';

/// Tab "Submit" — form pengajuan lembur: tanggal, jam mulai/selesai, jam
/// lembur, alasan.
///
/// Jam lembur diisi user, bukan dihitung dari jam mulai dan selesai, karena
/// waktu istirahat tidak ikut dihitung. Jam selesai yang lebih awal dari jam
/// mulai berarti lembur melewati tengah malam.
///
/// Ada dua aksi: "Submit Request" (langsung diajukan) dan "Save as Draft"
/// (disimpan dulu, belum diajukan). Keduanya memakai validasi yang sama.
///
/// Bila [editing] diisi, form dipakai untuk mengedit draft: isian terisi dari
/// draft itu, "Submit Request" memakai [OvertimeSaveMode.release] (simpan lalu
/// rilis), dan "Update Draft" memakai [OvertimeSaveMode.draft]. Label ini sama
/// dengan form edit draft di Leave Request.
///
/// Pengiriman dilakukan layar induk lewat [onSubmit]; bila gagal, pesannya
/// tampil di sini dan isian form tetap ada.
class OvertimeSubmitTab extends StatefulWidget {
  const OvertimeSubmitTab({super.key, required this.onSubmit, this.editing});

  /// Draft yang sedang diedit; null untuk pengajuan baru.
  final OvertimeRequestEntry? editing;

  final Future<void> Function(
    OvertimeSubmission submission,
    OvertimeSaveMode mode,
  ) onSubmit;

  @override
  State<OvertimeSubmitTab> createState() => _OvertimeSubmitTabState();
}

class _OvertimeSubmitTabState extends State<OvertimeSubmitTab> {
  final _reasonCtrl = TextEditingController();
  final _hoursCtrl = TextEditingController();

  DateTime? _date;
  TimeOfDay? _start;
  TimeOfDay? _end;
  String? _error;

  /// Aksi yang sedang berjalan; null bila tidak ada. Selama terisi, kedua
  /// tombol tidak menerima ketukan baru.
  OvertimeSaveMode? _saving;

  @override
  void initState() {
    super.initState();

    final entry = widget.editing;
    if (entry == null) return;

    _date = entry.date;
    _start = entry.start;
    _end = entry.end;
    _reasonCtrl.text = entry.reason;

    final hours = entry.durationHours;
    if (hours != null) _hoursCtrl.text = _hoursText(hours);
  }

  /// 4.0 → "4", 7.5 → "7.5".
  static String _hoursText(double hours) => hours == hours.roundToDouble()
      ? hours.toStringAsFixed(0)
      : hours.toString();

  bool get _isEditing => widget.editing != null;

  @override
  void dispose() {
    _reasonCtrl.dispose();
    _hoursCtrl.dispose();
    super.dispose();
  }

  /// Selisih jam mulai dan selesai, bila keduanya sudah diisi dan berbeda.
  int? get _minutes {
    final start = _start;
    final end = _end;
    if (start == null || end == null) return null;

    final minutes = overtimeMinutesBetween(start, end);
    return minutes > 0 ? minutes : null;
  }

  bool get _crossesMidnight {
    final start = _start;
    final end = _end;
    if (start == null || end == null) return false;

    return end.hour * 60 + end.minute < start.hour * 60 + start.minute;
  }

  Future<void> _save(OvertimeSaveMode mode) async {
    if (_saving != null) return;

    final date = _date;
    final start = _start;
    final end = _end;
    final reason = _reasonCtrl.text.trim();
    final hoursText = _hoursCtrl.text.trim();

    if (date == null ||
        start == null ||
        end == null ||
        hoursText.isEmpty ||
        reason.isEmpty) {
      setState(() => _error = 'Please complete all required fields.');
      return;
    }

    final minutes = _minutes;
    if (minutes == null) {
      setState(() => _error = 'End time must be different from start time.');
      return;
    }

    final hours = parseOvertimeHours(hoursText);
    if (hours == null) {
      setState(() => _error = 'Overtime hours must be a number above 0.');
      return;
    }
    if (hours > minutes / 60) {
      setState(() => _error =
          'Overtime hours cannot exceed the time between start and end.');
      return;
    }

    setState(() {
      _error = null;
      _saving = mode;
    });

    try {
      await widget.onSubmit(
        OvertimeSubmission(
          date: date,
          start: start,
          end: end,
          durationHours: hours,
          reason: reason,
        ),
        mode,
      );
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e, stack) {
      AppLogger.error(
          'Pengajuan lembur gagal dikirim (${mode.name})', e, stack);
      if (mounted) {
        setState(() => _error = mode == OvertimeSaveMode.draft
            ? 'Failed to save draft. Please try again.'
            : 'Failed to submit overtime. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _saving = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final minutes = _minutes;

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
                  'OVERTIME DETAILS',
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
                AppDateField(
                  label: 'Date',
                  value: _date,
                  required: true,
                  onChanged: (value) => setState(() => _date = value),
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: AppTimeField(
                        label: 'Start Time',
                        value: _start,
                        required: true,
                        onChanged: (value) => setState(() => _start = value),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: AppTimeField(
                        label: 'End Time',
                        value: _end,
                        required: true,
                        onChanged: (value) => setState(() => _end = value),
                      ),
                    ),
                  ],
                ),
                if (minutes != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.overtimeBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.timer_outlined,
                            size: 16, color: AppColors.overtime),
                        const SizedBox(width: 8),
                        Text(
                          'Start to end: ${formatOvertimeDuration(minutes)}'
                          '${_crossesMidnight ? ' (ends next day)' : ''}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.overtime,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                AppTextField(
                  label: 'Overtime Hours',
                  controller: _hoursCtrl,
                  hint: 'Excluding breaks, e.g. 2.5',
                  required: true,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                ),
                const SizedBox(height: 16),
                AppTextField(
                  label: 'Reason',
                  controller: _reasonCtrl,
                  hint: 'Why do you need to work overtime?',
                  required: true,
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
            isLoading: _saving == OvertimeSaveMode.release,
            enabled: _saving == null,
            onTap: () => _save(OvertimeSaveMode.release),
          ),
          const SizedBox(height: 10),
          _ActionButton(
            label: _isEditing ? 'Update Draft' : 'Save as Draft',
            filled: false,
            isLoading: _saving == OvertimeSaveMode.draft,
            enabled: _saving == null,
            onTap: () => _save(OvertimeSaveMode.draft),
          ),
        ],
      ),
    );
  }
}

/// Tombol aksi form: [filled] untuk aksi utama (Submit Request), outline untuk
/// aksi sekunder (Save as Draft / Update Draft). Keduanya memakai padding yang
/// sama supaya tingginya sama; spinner tampil di tombol yang sedang berjalan.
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
