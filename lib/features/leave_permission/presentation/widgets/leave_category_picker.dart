import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/leave_category.dart';

/// Pengganti dropdown biasa untuk memilih [LeaveCategory].
///
/// Dengan 14 kategori, dropdown bawaan sulit dipakai di layar HP: daftar
/// panjang, tanpa ikon, dan tanpa pencarian. Di sini field-nya tampil seperti
/// input biasa, lalu mengetuknya membuka bottom sheet berisi kolom cari dan
/// daftar kategori lengkap dengan ikon dan kode (CD, MC, UPL, ...).
///
/// [value] boleh null: field menampilkan placeholder "Select category" supaya
/// pengguna harus memilih sendiri, bukan tak sengaja mengajukan kategori
/// pertama di daftar.
class LeaveCategoryPicker extends StatelessWidget {
  const LeaveCategoryPicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.label = 'Leave Category',
    this.required = true,
    this.errorText,
  });

  final LeaveCategory? value;
  final ValueChanged<LeaveCategory> onChanged;
  final String label;
  final bool required;

  /// Pesan error di bawah field; null bila tidak ada.
  final String? errorText;

  Future<void> _open(BuildContext context) async {
    FocusScope.of(context).unfocus();

    final picked = await showModalBottomSheet<LeaveCategory>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _CategorySheet(selected: value),
    );

    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final selected = value;
    final hasError = errorText != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text.rich(
          TextSpan(
            text: label,
            children: [
              if (required)
                TextSpan(
                  text: ' *',
                  style: TextStyle(color: AppColors.rejected),
                ),
            ],
          ),
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.textMid,
          ),
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: () => _open(context),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: hasError ? AppColors.rejected : AppColors.border,
                width: hasError ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                _IconTile(
                  icon: selected?.icon ?? Icons.category_outlined,
                  active: selected != null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    selected?.label ?? 'Select category',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight:
                          selected != null ? FontWeight.w600 : FontWeight.w400,
                      color: selected != null
                          ? AppColors.text
                          : AppColors.textMuted,
                    ),
                  ),
                ),
                if (selected != null) ...[
                  const SizedBox(width: 8),
                  _CodeBadge(code: selected.code),
                ],
                const SizedBox(width: 4),
                Icon(Icons.keyboard_arrow_down_rounded,
                    color: AppColors.textMuted),
              ],
            ),
          ),
        ),
        if (hasError) ...[
          const SizedBox(height: 6),
          Text(
            errorText!,
            style: TextStyle(fontSize: 12, color: AppColors.rejected),
          ),
        ],
      ],
    );
  }
}

class _CategorySheet extends StatefulWidget {
  const _CategorySheet({required this.selected});

  final LeaveCategory? selected;

  @override
  State<_CategorySheet> createState() => _CategorySheetState();
}

class _CategorySheetState extends State<_CategorySheet> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<LeaveCategory> get _filtered {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return LeaveCategoryX.all;

    return LeaveCategoryX.all
        .where((c) =>
            c.label.toLowerCase().contains(q) ||
            c.code.toLowerCase().contains(q))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final items = _filtered;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.75,
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Select Leave Category',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.text,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _query = v),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Search name or code',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(() {
                            _searchCtrl.clear();
                            _query = '';
                          }),
                        ),
                  isDense: true,
                  filled: true,
                  fillColor: AppColors.bg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            Expanded(
              child: items.isEmpty
                  ? Center(
                      child: Text(
                        'No category found',
                        style: TextStyle(color: AppColors.textMuted),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
                      itemCount: items.length,
                      separatorBuilder: (_, __) =>
                          Divider(height: 1, color: AppColors.border),
                      itemBuilder: (context, i) {
                        final c = items[i];
                        final isSelected = c == widget.selected;

                        return ListTile(
                          onTap: () => Navigator.of(context).pop(c),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          tileColor: isSelected ? AppColors.primaryLight : null,
                          leading: _IconTile(icon: c.icon, active: isSelected),
                          title: Text(
                            c.label,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: AppColors.text,
                            ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _CodeBadge(code: c.code),
                              if (isSelected) ...[
                                const SizedBox(width: 8),
                                Icon(Icons.check_circle,
                                    size: 20, color: AppColors.primaryText),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IconTile extends StatelessWidget {
  const _IconTile({required this.icon, required this.active});

  final IconData icon;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: active ? AppColors.primaryLight : AppColors.bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(
        icon,
        size: 20,
        color: active ? AppColors.primaryText : AppColors.textMuted,
      ),
    );
  }
}

class _CodeBadge extends StatelessWidget {
  const _CodeBadge({required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(
        code,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: AppColors.textMid,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}
