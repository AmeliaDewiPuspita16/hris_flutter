import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../../../../../core/network/api_exception.dart';
import '../../../../../../../core/theme/app_colors.dart';
import '../../../../../../../core/theme/app_text_styles.dart';
import '../../../../../../../core/widgets/app_error_view.dart';
import '../../data/inventory_stock_opname_repository.dart';
import '../widgets/opname_app_bar.dart';

/// PDF satu opname di dalam aplikasi: dokumen yang sama dengan Export PDF di
/// web (`GET stock-opname/{id}/pdf`).
///
/// Byte PDF diambil lewat repository (token yang sama dengan request lain)
/// lalu dirender dari memori dengan `PdfViewer.data`, jadi tidak ada salinan
/// berkas di cache HP.
class OpnamePdfScreen extends StatefulWidget {
  const OpnamePdfScreen({super.key, required this.id, required this.code});

  final int id;

  /// Kode opname (mis. SOP00025), untuk judul.
  final String code;

  @override
  State<OpnamePdfScreen> createState() => _OpnamePdfScreenState();
}

class _OpnamePdfScreenState extends State<OpnamePdfScreen> {
  late Future<Uint8List> _bytes = _load();

  Future<Uint8List> _load() =>
      context.read<InventoryStockOpnameRepository>().fetchPdf(widget.id);

  static PdfViewerParams get _params => PdfViewerParams(
        backgroundColor: AppColors.bg,
        margin: 12,
        errorBannerBuilder: _buildRenderError,
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: OpnameAppBar(title: widget.code),
      body: FutureBuilder<Uint8List>(
        future: _bytes,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            final error = snapshot.error;
            return AppErrorView(
              message: error is ApiException
                  ? error.message
                  : 'Failed to load the PDF. Please try again.',
              onRetry: () => setState(() => _bytes = _load()),
            );
          }

          final bytes = snapshot.data;
          if (bytes == null) {
            return Center(
              child: CircularProgressIndicator(color: AppColors.primaryText),
            );
          }

          return PdfViewer.data(
            bytes,
            // Wajib unik per sumber (lihat dokumentasi `PdfViewer.data`).
            sourceName: 'stock-opname-${widget.id}',
            params: _params,
          );
        },
      ),
    );
  }

  /// Byte sudah sampai tapi tidak bisa dibaca sebagai PDF.
  static Widget _buildRenderError(
    BuildContext context,
    Object error,
    StackTrace? stackTrace,
    PdfDocumentRef documentRef,
  ) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          'The PDF file is corrupted and cannot be shown.',
          textAlign: TextAlign.center,
          style: AppTextStyles.bodyMuted,
        ),
      ),
    );
  }
}
