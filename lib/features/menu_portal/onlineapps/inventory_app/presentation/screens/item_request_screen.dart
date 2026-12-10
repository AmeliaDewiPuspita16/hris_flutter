import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../../core/logging/app_logger.dart';
import '../../../../../../core/network/api_exception.dart';
import '../../../../../../core/theme/app_colors.dart';
import '../../../../../../core/widgets/app_error_view.dart';
import '../../../../../../core/widgets/app_shimmer.dart';
import '../../../../../../core/widgets/app_text_field.dart';
import '../../../../shared/presentation/widgets/portal_category_page.dart';
import '../../data/inventory_item_request_repository.dart';
import '../../domain/item_request_status.dart';
import '../../domain/item_request_entry.dart';
import '../../domain/item_request_stock_option.dart';
import '../bloc/list/item_request_list_bloc.dart';
import '../bloc/list/item_request_list_event.dart';
import '../bloc/list/item_request_list_state.dart';
import '../bloc/verification/item_request_verification_bloc.dart';
import '../bloc/verification/item_request_verification_event.dart';
import '../bloc/verification/item_request_verification_state.dart';
import '../widgets/item_request_cancel_dialog.dart';
import '../widgets/item_request_decision_dialog.dart';
import '../widgets/item_request_detail_sheet.dart';
import '../widgets/item_request_empty_state.dart';
import '../widgets/item_request_filter_bar.dart';
import '../widgets/item_request_filter_sheet.dart';
import '../widgets/item_request_row.dart';
import '../widgets/item_request_tabs.dart';
import '../widgets/item_request_verification_tab.dart';
import 'add_item_request_screen.dart';

/// Layar Inventory > Item Request.
///
/// - Tab **Request** ("Request Items"): daftar request SEMUA user, tombol
///   Add Request (FAB), dan Edit / Cancel pada request milik sendiri yang
///   masih pending.
/// - Tab **HOD Approval**: seragam HR & GA yang menunggu HOD (role `hod`)
///   sebelum masuk antrean Inventory Admin.
/// - Tab **Verification** ("Verification Requests"): antrean Approve /
///   Reject Inventory Admin. Hanya tampil untuk akun yang diizinkan server
///   (lihat [ItemRequestVerificationState.showTab]).
///
/// User biasa cuma melihat daftar Request tanpa tab bar.
class ItemRequestScreen extends StatefulWidget {
  const ItemRequestScreen({
    super.key,
    this.itemRequestRepository,
    this.initialTab = ItemRequestTab.request,
  });

  /// Repository API. Kalau kosong diambil dari `RepositoryProvider`.
  final InventoryItemRequestRepository? itemRequestRepository;

  /// Tab yang dibuka begitu tersedia (mis. HOD Approval dari banner
  /// Approvals waiting). Bila tab itu tidak tampil untuk user ini, layar
  /// tetap di Request.
  final ItemRequestTab initialTab;

  @override
  State<ItemRequestScreen> createState() =>
      _ItemRequestScreenState();
}

enum ItemRequestTab { request, hod, verification }

class _ItemRequestScreenState extends State<ItemRequestScreen> {
  late final InventoryItemRequestRepository _itemRequests;
  late final ItemRequestListBloc _listBloc;
  late final ItemRequestVerificationBloc _verifyBloc;
  late final ItemRequestVerificationBloc _hodBloc;
  final List<StreamSubscription<ItemRequestVerificationState>> _queueSubs = [];

  final _searchController = TextEditingController();
  String _query = '';
  ItemRequestTab _tab = ItemRequestTab.request;

  /// [ItemRequestScreen.initialTab] yang belum dibuka karena tabnya belum
  /// diketahui tampil atau tidak.
  ItemRequestTab? _pendingInitialTab;

  /// Menunda permintaan ke server sampai pengguna berhenti mengetik.
  Timer? _searchDebounce;

  /// Pilihan chip status; diganti isi `options.statuses` begitu termuat.
  List<ItemRequestStatus> _statuses = ItemRequestFilterBar.defaultStatuses;

  /// Penyaring daftar Request, dipilih lewat tombol filter di samping search.
  ItemRequestFilter _requestFilter = ItemRequestFilter.none;

  /// Barang dari `options` menurut id, untuk daftar store di dialog Approve.
  /// Null = options belum / gagal dimuat.
  Map<int, ItemRequestStockOption>? _itemsById;

  /// Admin / Inventory Admin / QC / FAIC (`can_see_others`): melihat request
  /// semua departemen, jadi departemen pemilik barang ditampilkan di detail.
  bool _canSeeOthers = false;

  /// id request yang sedang dibatalkan; barisnya dikunci selama itu.
  final Set<int> _busyIds = {};

  @override
  void initState() {
    super.initState();
    _itemRequests = widget.itemRequestRepository ??
        context.read<InventoryItemRequestRepository>();

    _listBloc = ItemRequestListBloc(repository: _itemRequests)
      ..add(const ItemRequestListStarted());
    _loadOptions();

    // Antrean baru dimuat setelah `options.permissions` diketahui (lihat
    // [_loadOptions]); user biasa tidak pernah memanggil endpoint-nya.
    _verifyBloc = ItemRequestVerificationBloc(repository: _itemRequests);
    _hodBloc = ItemRequestVerificationBloc(
      repository: _itemRequests,
      queue: ItemRequestQueue.hod,
    );

    if (widget.initialTab != ItemRequestTab.request) {
      _pendingInitialTab = widget.initialTab;
    }
    // Tab bar dan badge bergantung pada kedua antrean.
    for (final bloc in [_verifyBloc, _hodBloc]) {
      var previous = bloc.state;
      _queueSubs.add(bloc.stream.listen((state) {
        final changed = state.showTab != previous.showTab ||
            state.pending != previous.pending ||
            state.resolved != previous.resolved;
        previous = state;
        if (changed && mounted) setState(_syncTab);
      }));
    }
  }

  /// Tab yang tampil untuk user ini, urut kiri ke kanan.
  List<ItemRequestTab> get _tabs => [
        ItemRequestTab.request,
        if (_hodBloc.state.showTab) ItemRequestTab.hod,
        if (_verifyBloc.state.showTab) ItemRequestTab.verification,
      ];

  /// Buka [_pendingInitialTab] begitu tampil, dan kembali ke Request bila tab
  /// aktif hilang (mis. server membalas 403).
  void _syncTab() {
    final tabs = _tabs;
    final wanted = _pendingInitialTab;
    if (wanted != null) {
      final bloc = wanted == ItemRequestTab.hod ? _hodBloc : _verifyBloc;
      if (tabs.contains(wanted)) {
        _tab = wanted;
        _pendingInitialTab = null;
      } else if (bloc.state.resolved) {
        _pendingInitialTab = null;
      }
    }
    if (!tabs.contains(_tab)) _tab = ItemRequestTab.request;
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    for (final sub in _queueSubs) {
      sub.cancel();
    }
    _listBloc.close();
    _verifyBloc.close();
    _hodBloc.close();
    _searchController.dispose();
    super.dispose();
  }

  /// `options` memberi dua hal: chip status (`statuses`) dan hak akses
  /// (`permissions`) yang menentukan apakah tab Verification dimuat.
  ///
  /// Gagal dimuat bukan masalah untuk chip: chip bawaan (Pending / Approved /
  /// Rejected) tetap dipakai. Untuk hak akses, bila `options` gagal antrean
  /// tetap dicoba dimuat dan server yang memutuskan (403 -> tab disembunyikan).
  Future<void> _loadOptions() async {
    try {
      final options = await _itemRequests.fetchOptions();
      if (!mounted) return;

      setState(() {
        if (options.statuses.isNotEmpty) _statuses = options.statuses;
        _itemsById = {for (final item in options.items) item.id: item};
        _canSeeOthers = options.permissions.canSeeOthers;
      });
      final permissions = options.permissions;
      if (permissions.canOpenVerification) _startVerification();
      if (permissions.isHod) _startHod();
      // Bukan HOD tapi verifier: tab antrean yang ada adalah Verification.
      if (_pendingInitialTab == ItemRequestTab.hod &&
          !permissions.isHod &&
          permissions.canOpenVerification) {
        _pendingInitialTab = ItemRequestTab.verification;
      }
      // Antrean yang tidak dimuat tidak akan pernah tampil: lepaskan
      // permintaan tab awal untuknya.
      if ((_pendingInitialTab == ItemRequestTab.hod && !permissions.isHod) ||
          (_pendingInitialTab == ItemRequestTab.verification &&
              !permissions.canOpenVerification)) {
        _pendingInitialTab = null;
      }
    } on ApiException catch (e) {
      AppLogger.info('Opsi Item Request gagal dimuat: ${e.message}');
      if (mounted) _startQueuesBlind();
    } catch (e, stack) {
      AppLogger.error('Opsi Item Request gagal tak terduga', e, stack);
      if (mounted) _startQueuesBlind();
    }
  }

  /// `options` gagal: kedua antrean dicoba, server yang memutuskan (403 ->
  /// tab disembunyikan).
  void _startQueuesBlind() {
    _startVerification();
    _startHod();
  }

  void _startVerification() {
    _verifyBloc.add(const ItemRequestVerificationStarted());
  }

  void _startHod() {
    _hodBloc.add(const ItemRequestVerificationStarted());
  }

  bool get _filtering => _query.trim().isNotEmpty || _requestFilter.isActive;

  /// Kirim status + kata kunci + "My requests" saat ini ke server. Kata kunci
  /// yang sama juga menyaring antrean Verification (di server).
  void _applyListFilter() {
    _verifyBloc.add(ItemRequestVerificationSearchChanged(_query.trim()));
    if (_hodBloc.state.showTab) {
      _hodBloc.add(ItemRequestVerificationSearchChanged(_query.trim()));
    }
    _listBloc.add(ItemRequestListFilterChanged(
      ItemRequestListFilter(
        status: _requestFilter.status,
        search: _query.trim(),
        mine: _requestFilter.onlyMine,
      ),
    ));
  }

  void _onSearchChanged(String value) {
    setState(() => _query = value);
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) _applyListFilter();
    });
  }

  void _setStatus(String? code) {
    setState(() {
      _requestFilter = ItemRequestFilter(
        status: code,
        onlyMine: _requestFilter.onlyMine,
      );
    });
    _applyListFilter();
  }

  void _toggleMine() {
    setState(() {
      _requestFilter = ItemRequestFilter(
        status: _requestFilter.status,
        onlyMine: !_requestFilter.onlyMine,
      );
    });
    _applyListFilter();
  }

  void _clearFilters() {
    _searchDebounce?.cancel();
    setState(() {
      _searchController.clear();
      _query = '';
      _requestFilter = ItemRequestFilter.none;
    });
    _applyListFilter();
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  /// Request berubah di server: daftar dimuat ulang, dan antrean verifikasi
  /// ikut bila tab itu aktif untuk user ini.
  void _reloadAll() {
    _listBloc.add(const ItemRequestListRefreshed());
    if (_verifyBloc.state.showTab) {
      _verifyBloc.add(const ItemRequestVerificationRefreshed());
    }
    if (_hodBloc.state.showTab) {
      _hodBloc.add(const ItemRequestVerificationRefreshed());
    }
  }

  Future<void> _addRequest() async {
    // Hasilnya pesan sukses dari server (mis. disetujui otomatis atau
    // menunggu persetujuan), null bila layar ditutup tanpa submit.
    final message = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => AddItemRequestScreen(repository: _itemRequests),
      ),
    );
    if (message == null || !mounted) return;

    _reloadAll();
    // Kosongkan search & penyaring supaya request baru tidak tersaring.
    _clearFilters();
    _toast(message);
  }

  Future<void> _edit(ItemRequestEntry item) async {
    final message = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => AddItemRequestScreen(
          repository: _itemRequests,
          initialItem: item,
          // Edit ditolak karena line sudah diputuskan: muat ulang daftar.
          onOutdated: _reloadAll,
        ),
      ),
    );
    if (message == null || !mounted) return;

    _reloadAll();
    _toast(message);
  }

  Future<void> _cancel(ItemRequestEntry item) async {
    if (!await ItemRequestCancelDialog.show(context, item)) return;
    if (!mounted) return;

    setState(() => _busyIds.add(item.id));
    try {
      await _itemRequests.cancelLine(item.id);
      if (!mounted) return;
      _reloadAll();
      _toast('${item.code} cancelled');
    } on ApiException catch (e) {
      if (!mounted) return;
      _toast(e.message);
    } catch (e, stack) {
      AppLogger.error('Cancel item request gagal tak terduga', e, stack);
      if (!mounted) return;
      _toast('An unexpected error occurred. Please try again.');
    } finally {
      if (mounted) setState(() => _busyIds.remove(item.id));
    }
  }

  /// Keputusan verifier atas satu LINE. Keduanya minta konfirmasi dulu karena
  /// tidak bisa dibatalkan dari aplikasi (approve mengurangi stok; reject
  /// tanpa alasan karena server tidak menyimpannya).
  Future<void> _decide(
    ItemRequestEntry item, {
    required bool approved,
  }) async {
    ItemRequestLocation? store;
    if (approved) {
      final approval = await showItemRequestApproveDialog(
        context,
        item,
        stores: _storesFor(item),
      );
      if (approval == null || !mounted) return;
      store = approval.store;
    } else {
      final confirmed = await showItemRequestRejectDialog(context, item);
      if (!confirmed || !mounted) return;
    }

    _verifyBloc.add(ItemRequestVerificationDecided(
      item: item,
      approved: approved,
      store: store,
    ));
  }

  /// Keputusan HOD atas satu LINE seragam: cukup konfirmasi, tanpa store.
  Future<void> _decideAsHod(
    ItemRequestEntry item, {
    required bool approved,
  }) async {
    final confirmed = await showItemRequestHodDecisionDialog(
      context,
      item,
      approve: approved,
    );
    if (!confirmed || !mounted) return;

    _hodBloc.add(ItemRequestVerificationDecided(item: item, approved: approved));
  }

  /// Ketuk kartu di tab HOD Approval: detail (dengan progress), Approve /
  /// Reject bila `can_hod_decide`.
  void _openHodDetail(ItemRequestEntry item) {
    showItemRequestDetailSheet(
      context,
      item,
      repository: _itemRequests,
      showDepartment: _canSeeOthers,
      onApprove: item.canHodDecide
          ? () => _decideAsHod(item, approved: true)
          : null,
      onReject: item.canHodDecide
          ? () => _decideAsHod(item, approved: false)
          : null,
    );
  }

  /// Store yang bisa dipilih saat approve [item]: lokasi barangnya dari
  /// `options`, disaring per ukuran untuk seragam. Null bila barangnya tidak
  /// ada di options user ini (mis. Admin meng-approve barang departemen
  /// lain) — server yang memilih store-nya.
  List<ItemRequestLocation>? _storesFor(ItemRequestEntry item) {
    final option = _itemsById?[item.itemId];
    if (option == null) return null;
    return option.locationsFor(sizeId: item.size?.id);
  }

  /// Ketuk kartu di tab Request: buka detail. Edit / Cancel hanya muncul bila
  /// server mengizinkan (request milik sendiri yang masih pending).
  void _openDetail(ItemRequestEntry item) {
    showItemRequestDetailSheet(
      context,
      item,
      repository: _itemRequests,
      showDepartment: _canSeeOthers,
      onEdit: item.canEdit ? () => _edit(item) : null,
      onCancel: item.canCancel ? () => _cancel(item) : null,
    );
  }

  /// Ketuk kartu di tab Verification: detail (dengan stok saat ini), dan
  /// tombol Approve / Reject hanya bila server mengizinkan (`can_verify`;
  /// Reviewer cuma melihat).
  void _openVerificationDetail(ItemRequestEntry item) {
    showItemRequestDetailSheet(
      context,
      item,
      repository: _itemRequests,
      showDepartment: _canSeeOthers,
      onApprove: item.canVerify ? () => _decide(item, approved: true) : null,
      onReject: item.canVerify ? () => _decide(item, approved: false) : null,
    );
  }

  Future<void> _refreshRequests() async {
    _listBloc.add(const ItemRequestListRefreshed());
    await _listBloc.stream
        .firstWhere((s) => s.status != ItemRequestListStatus.loading);
  }

  /// Seperti [_onListScroll], untuk antrean Verification / HOD Approval.
  bool Function(ScrollNotification) _onQueueScroll(
    ItemRequestVerificationBloc bloc,
  ) =>
      (notification) {
        if (notification.depth != 0 ||
            notification.metrics.axis != Axis.vertical) {
          return false;
        }
        if (notification.metrics.extentAfter < 300) {
          bloc.add(const ItemRequestVerificationNextPageRequested());
        }
        return false;
      };

  Future<void> _refreshQueue(ItemRequestVerificationBloc bloc) async {
    bloc.add(const ItemRequestVerificationRefreshed());
    await bloc.stream
        .firstWhere((s) => s.status != ItemRequestVerificationStatus.loading);
  }

  /// Dekat dasar daftar -> minta halaman berikutnya. Lewat notifikasi, bukan
  /// `ScrollController` sendiri: daftar harus memakai
  /// `PrimaryScrollController` supaya menyatu dengan header
  /// `PortalModulePage`.
  bool _onListScroll(ScrollNotification notification) {
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) {
      return false;
    }
    if (notification.metrics.extentAfter < 300) {
      _listBloc.add(const ItemRequestListNextPageRequested());
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final tabs = _tabs;
    final showTabs = tabs.length > 1;

    return PortalModulePage(
      title: 'Item Request',
      subtitle: 'Request items from stock and track their approval.',
      illustrationAsset: PortalCategoryPage.stationeryIllustration,
      // Add Request hanya relevan di tab Request; di tab antrean tombol ini
      // cuma menutupi kartu.
      floatingActionButton: _tab != ItemRequestTab.request
          ? null
          : FloatingActionButton(
              onPressed: _addRequest,
              backgroundColor: AppColors.solid(AppColors.orange),
              foregroundColor: Colors.white,
              tooltip: 'Add Request',
              child: const Icon(Icons.add),
            ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildSearchRow(),
                  // Bukan verifier / HOD (atau belum diketahui): tanpa tab bar.
                  if (showTabs)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: ItemRequestTabs(
                        labels: [for (final t in tabs) _tabLabel(t)],
                        icons: [for (final t in tabs) _tabIcon(t)],
                        // Tiga tab tidak muat sebaris di HP: ikon di atas,
                        // label di bawah.
                        stacked: tabs.length > 2,
                        activeIndex: tabs.indexOf(_tab),
                        badgeCounts: {
                          for (var i = 0; i < tabs.length; i++)
                            if (_queueOf(tabs[i]) case final bloc?)
                              i: bloc.state.pending,
                        },
                        onChanged: (i) => setState(() => _tab = tabs[i]),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: showTabs ? _buildTabs(tabs) : _buildRequestList(),
            ),
          ],
        ),
      ),
    );
  }

  ItemRequestVerificationBloc? _queueOf(ItemRequestTab tab) => switch (tab) {
        ItemRequestTab.request => null,
        ItemRequestTab.hod => _hodBloc,
        ItemRequestTab.verification => _verifyBloc,
      };

  static String _tabLabel(ItemRequestTab tab) => switch (tab) {
        ItemRequestTab.request => 'Request',
        ItemRequestTab.hod => 'HOD Approval',
        ItemRequestTab.verification => 'Verification',
      };

  static IconData _tabIcon(ItemRequestTab tab) => switch (tab) {
        ItemRequestTab.request => Icons.format_list_bulleted_rounded,
        ItemRequestTab.hod => Icons.how_to_reg_outlined,
        ItemRequestTab.verification => Icons.fact_check_outlined,
      };

  /// Kolom search selebar layar. Toggle "My requests" ada di baris chip
  /// (lihat [ItemRequestFilterBar]), bukan lagi tombol ikon di sini.
  Widget _buildSearchRow() {
    return AppTextField(
      controller: _searchController,
      hint: 'Search request...',
      icon: Icons.search,
      onChanged: _onSearchChanged,
    );
  }

  /// IndexedStack menjaga tab lain tetap "hidup" di belakang layar saat
  /// berpindah, jadi posisi scroll & isi pencarian tidak reset.
  Widget _buildTabs(List<ItemRequestTab> tabs) {
    return IndexedStack(
      index: tabs.indexOf(_tab),
      children: [
        // Tab tersembunyi dilepas dari scroll header, lihat
        // `PortalTabScrollScope`.
        for (final tab in tabs)
          PortalTabScrollScope(
            active: _tab == tab,
            child: switch (tab) {
              ItemRequestTab.request => _buildRequestList(),
              ItemRequestTab.hod => _buildQueueTab(_hodBloc, hod: true),
              ItemRequestTab.verification =>
                _buildQueueTab(_verifyBloc, hod: false),
            },
          ),
      ],
    );
  }

  /// BlocConsumer (bukan BlocBuilder) karena selain menggambar antrean, tab
  /// ini juga menampilkan snackbar hasil keputusan. IndexedStack membangun
  /// semua tab, jadi snackbar tetap muncul walau sedang di tab lain.
  Widget _buildQueueTab(ItemRequestVerificationBloc bloc, {required bool hod}) {
    return BlocConsumer<ItemRequestVerificationBloc,
        ItemRequestVerificationState>(
      bloc: bloc,
      listenWhen: (previous, current) =>
          current.notice != null && !identical(previous.notice, current.notice),
      listener: (context, state) {
        final notice = state.notice!;
        _toast(notice.message);
        // Keputusan mengubah status di daftar Request; persetujuan HOD juga
        // memasukkan line ke antrean Verification.
        if (!notice.isError) {
          _listBloc.add(const ItemRequestListRefreshed());
          if (hod && _verifyBloc.state.showTab) {
            _verifyBloc.add(const ItemRequestVerificationRefreshed());
          }
        }
      },
      builder: (context, state) {
        if (state.isFirstLoad) return const _VerificationSkeleton();

        if (state.status == ItemRequestVerificationStatus.failure) {
          return AppErrorView(
            message: state.errorMessage ??
                (hod
                    ? 'Failed to load HOD approvals.'
                    : 'Failed to load verification requests.'),
            onRetry: () => bloc.add(const ItemRequestVerificationRefreshed()),
          );
        }

        return NotificationListener<ScrollNotification>(
          onNotification: _onQueueScroll(bloc),
          child: ItemRequestVerificationTab(
            hod: hod,
            items: state.items,
            pending: state.pending,
            busyIds: state.busyIds,
            loadingMore: state.loadingMore,
            onRefresh: () => _refreshQueue(bloc),
            onApprove: (item) => hod
                ? _decideAsHod(item, approved: true)
                : _decide(item, approved: true),
            onReject: (item) => hod
                ? _decideAsHod(item, approved: false)
                : _decide(item, approved: false),
            onOpen: hod ? _openHodDetail : _openVerificationDetail,
          ),
        );
      },
    );
  }

  /// Chip status di atas daftar Request (penyaringan oleh server), lalu
  /// daftarnya.
  Widget _buildRequestList() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: ItemRequestFilterBar(
            statuses: _statuses,
            status: _requestFilter.status,
            onStatusChanged: _setStatus,
            onlyMine: _requestFilter.onlyMine,
            onMineChanged: (_) => _toggleMine(),
          ),
        ),
        Expanded(child: _buildRequestBody()),
      ],
    );
  }

  Widget _buildRequestBody() {
    return BlocBuilder<ItemRequestListBloc, ItemRequestListState>(
      bloc: _listBloc,
      builder: (context, state) {
        if (state.isFirstLoad) return const _RequestListSkeleton();

        if (state.status == ItemRequestListStatus.failure) {
          return AppErrorView(
            message: state.errorMessage ?? 'Failed to load the request list.',
            onRetry: () => _listBloc.add(const ItemRequestListRefreshed()),
          );
        }

        final results = state.items;

        return RefreshIndicator(
          onRefresh: _refreshRequests,
          child: NotificationListener<ScrollNotification>(
            onNotification: _onListScroll,
            child: results.isEmpty
                // ListView (bukan Center saja) supaya tarik-untuk-refresh
                // tetap bisa dipakai saat daftar kosong.
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                    children: [
                      if (_filtering)
                        ItemRequestEmptyState(
                          icon: Icons.search_off_rounded,
                          title: 'No matching requests',
                          message:
                              'Try a different keyword or clear the filters.',
                          actionLabel: 'Clear filters',
                          onAction: _clearFilters,
                        )
                      else
                        const ItemRequestEmptyState(
                          icon: Icons.inventory_2_outlined,
                          title: 'No requests yet',
                          message:
                              'Tap + to request an item. Your requests and '
                              'their approval status will show up here.',
                        ),
                    ],
                  )
                : ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    // Padding bawah ekstra (88) supaya baris terakhir tidak
                    // tertutup FAB "Add Request".
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                    // +1 skeleton di dasar saat halaman berikutnya dimuat.
                    itemCount: results.length + (state.loadingMore ? 1 : 0),
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      if (index == results.length) {
                        return const _RequestRowSkeleton();
                      }

                      final item = results[index];
                      final busy = _busyIds.contains(item.id);
                      return Opacity(
                        opacity: busy ? 0.5 : 1,
                        child: IgnorePointer(
                          ignoring: busy,
                          child: ItemRequestRow(
                            item: item,
                            onTap: () => _openDetail(item),
                            onEdit: () => _edit(item),
                            onCancel: () => _cancel(item),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        );
      },
    );
  }
}

/// Skeleton layar penuh untuk load pertama daftar Request.
class _RequestListSkeleton extends StatelessWidget {
  const _RequestListSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        ShimmerList(
          itemCount: 5,
          itemBuilder: (context) => const _RequestRowSkeleton(),
        ),
      ],
    );
  }
}

/// Meniru [ItemRequestRow]: kode + badge status, jumlah + barang,
/// lalu dua baris alasan.
class _RequestRowSkeleton extends StatelessWidget {
  const _RequestRowSkeleton();

  @override
  Widget build(BuildContext context) {
    return const ShimmerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: ShimmerLine(width: 170, height: 14),
                ),
              ),
              SizedBox(width: 8),
              ShimmerBox(width: 64, height: 20, borderRadius: 20),
            ],
          ),
          SizedBox(height: 10),
          Row(
            children: [
              ShimmerBox(width: 52, height: 18, borderRadius: 20),
              SizedBox(width: 8),
              ShimmerLine(width: 150, height: 10),
            ],
          ),
          SizedBox(height: 10),
          ShimmerLine(height: 11),
          SizedBox(height: 6),
          ShimmerLine(width: 170, height: 11),
        ],
      ),
    );
  }
}

/// Skeleton tab Verification selagi antrean pertama dimuat.
class _VerificationSkeleton extends StatelessWidget {
  const _VerificationSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(2, 0, 0, 12),
          child: AppShimmer(child: ShimmerLine(width: 190, height: 12)),
        ),
        ShimmerList(
          itemCount: 4,
          itemBuilder: (context) => const ShimmerCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ShimmerLine(width: 170, height: 14),
                SizedBox(height: 10),
                Row(
                  children: [
                    ShimmerBox(width: 52, height: 18, borderRadius: 20),
                    SizedBox(width: 8),
                    ShimmerLine(width: 150, height: 10),
                  ],
                ),
                SizedBox(height: 10),
                ShimmerLine(height: 11),
                SizedBox(height: 14),
                Row(
                  children: [
                    Spacer(),
                    ShimmerBox(width: 78, height: 32, borderRadius: 8),
                    SizedBox(width: 8),
                    ShimmerBox(width: 78, height: 32, borderRadius: 8),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
