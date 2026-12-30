import 'package:material_ui/material_ui.dart';

import '../services/tuong_tac_api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/anh_dai_dien_chung.dart';

class ManHinhDanhSachTinNhan extends StatefulWidget {
  final bool laChuQuan;
  final String vaiTro;
  final bool hienAppBar;

  const ManHinhDanhSachTinNhan({
    super.key,
    this.laChuQuan = false,
    String? vaiTro,
    this.hienAppBar = true,
  }) : vaiTro = vaiTro ?? (laChuQuan ? 'CHU_CUA_HANG' : 'KHACH_HANG');

  @override
  State<ManHinhDanhSachTinNhan> createState() => ManHinhDanhSachTinNhanState();
}

class ManHinhDanhSachTinNhanState extends State<ManHinhDanhSachTinNhan> {
  static const _mauCam = FoodGoTheme.primary;
  final _api = TuongTacApiService();

  bool _dangTai = true;
  String? _loi;
  List<Map<String, dynamic>> _ds = [];

  @override
  void initState() {
    super.initState();
    taiLai();
  }

  Future<void> taiLai() async {
    if (!mounted) return;
    setState(() {
      _dangTai = true;
      _loi = null;
    });
    try {
      final data = await _api.danhSachHoiThoai();
      if (!mounted) return;
      setState(() {
        _ds = data;
        _dangTai = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loi = e.toString();
        _dangTai = false;
      });
    }
  }

  IconData _iconDoiTac(String? vaiTroDoiTac) => switch (vaiTroDoiTac) {
    'CHU_CUA_HANG' => Icons.storefront_rounded,
    'SHIPPER' => Icons.delivery_dining_rounded,
    _ => Icons.person_rounded,
  };

  Color _mauDoiTac(String? vaiTroDoiTac) => switch (vaiTroDoiTac) {
    'CHU_CUA_HANG' => FoodGoTheme.primary,
    'SHIPPER' => FoodGoTheme.success,
    _ => FoodGoTheme.info,
  };

  @override
  Widget build(BuildContext context) {
    final noiDung = _dangTai
        ? const Center(child: CircularProgressIndicator(color: _mauCam))
        : _loi != null
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Container(
                padding: const EdgeInsets.all(22),
                decoration: FoodGoTheme.cardDecoration(radius: FoodGoTheme.rXl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_loi!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: taiLai,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('Thử lại'),
                    ),
                  ],
                ),
              ),
            ),
          )
        : _ds.isEmpty
        ? RefreshIndicator(
            color: _mauCam,
            onRefresh: taiLai,
            child: ListView(
              padding: const EdgeInsets.all(32),
              children: [
                const SizedBox(height: 95),
                Center(
                  child: Container(
                    width: 92,
                    height: 92,
                    decoration: const BoxDecoration(
                      color: FoodGoTheme.primarySoft,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: 42,
                      color: _mauCam,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Chưa có cuộc trò chuyện nào',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: FoodGoTheme.ink,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.vaiTro == 'SHIPPER'
                      ? 'Mở chi tiết đơn đang giao để nhắn tin với chủ quán hoặc khách hàng.'
                      : widget.vaiTro == 'CHU_CUA_HANG'
                      ? 'Chưa có tin nhắn từ khách hàng hoặc shipper.'
                      : 'Bạn có thể nhắn tin trực tiếp từ trang cửa hàng hoặc chi tiết đơn hàng.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: FoodGoTheme.inkMuted,
                    fontSize: 13.5,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          )
        : RefreshIndicator(
            color: _mauCam,
            onRefresh: taiLai,
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
              itemCount: _ds.length,
              itemBuilder: (_, i) {
                final item = _ds[i];
                final maCuaHang = (item['maCuaHang'] as num).toInt();
                final maDoiTac = (item['maDoiTac'] as num).toInt();
                final maDon = (item['maDonHangGanNhat'] as num?)?.toInt();
                final soChuaDoc = (item['soChuaDoc'] as num?)?.toInt() ?? 0;
                final vaiTroDoiTac = item['vaiTroDoiTac']?.toString();
                final tenVaiTro =
                    item['tenVaiTroDoiTac']?.toString() ?? 'Đối tác';
                final tenDoiTac = item['tenDoiTac']?.toString() ?? 'Người dùng';
                final tenQuan = item['tenCuaHang']?.toString() ?? 'Cửa hàng';
                final anhDoiTac = item['anhDoiTac']?.toString().trim();
                final accent = _mauDoiTac(vaiTroDoiTac);

                final tieuDe = vaiTroDoiTac == 'CHU_CUA_HANG'
                    ? tenQuan
                    : '$tenDoiTac ($tenVaiTro)';
                final phuDeQuan = vaiTroDoiTac == 'CHU_CUA_HANG'
                    ? ''
                    : 'Quán: $tenQuan${maDon != null ? ' · Đơn #$maDon' : ''}';

                return InkWell(
                  borderRadius: BorderRadius.circular(FoodGoTheme.rLg),
                  onTap: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ManHinhPhongChat(
                          maCuaHang: maCuaHang,
                          tieuDe: tieuDe,
                          maDoiTac: maDoiTac,
                          maDonHang: maDon,
                          anhDoiTac: anhDoiTac,
                        ),
                      ),
                    );
                    taiLai();
                  },
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(13),
                    decoration: FoodGoTheme.cardDecoration(
                      radius: FoodGoTheme.rLg,
                      borderColor: soChuaDoc > 0
                          ? _mauCam.withValues(alpha: 0.35)
                          : null,
                    ),
                    child: Row(
                      children: [
                        AnhDaiDienChung(
                          url: anhDoiTac,
                          ten: vaiTroDoiTac == 'CHU_CUA_HANG'
                              ? tenQuan
                              : tenDoiTac,
                          radius: 25,
                          iconMacDinh: _iconDoiTac(vaiTroDoiTac),
                          mauNen: accent.withValues(alpha: 0.12),
                          mauIcon: accent,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tieuDe,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  color: FoodGoTheme.ink,
                                ),
                              ),
                              if (phuDeQuan.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  phuDeQuan,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: accent,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 3),
                              Text(
                                item['tinNhanCuoi']?.toString() ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: soChuaDoc > 0
                                      ? FoodGoTheme.ink
                                      : FoodGoTheme.inkMuted,
                                  fontWeight: soChuaDoc > 0
                                      ? FontWeight.w700
                                      : FontWeight.w400,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (soChuaDoc > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              gradient: FoodGoTheme.buttonGradient,
                              borderRadius: BorderRadius.circular(
                                FoodGoTheme.rPill,
                              ),
                            ),
                            child: Text(
                              soChuaDoc > 99 ? '99+' : '$soChuaDoc',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          )
                        else
                          Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              color: FoodGoTheme.surfaceAlt,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.chevron_right_rounded,
                              color: FoodGoTheme.inkSubtle,
                              size: 18,
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );

    if (!widget.hienAppBar) {
      return Container(
        color: FoodGoTheme.background,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border(
                  bottom: BorderSide(
                    color: FoodGoTheme.border.withValues(alpha: 0.7),
                  ),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: FoodGoTheme.primarySoft,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(
                      Icons.chat_bubble_rounded,
                      color: _mauCam,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Tin nhắn',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: FoodGoTheme.ink,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tải lại',
                    icon: const Icon(Icons.refresh_rounded, color: _mauCam),
                    onPressed: taiLai,
                  ),
                ],
              ),
            ),
            Expanded(child: noiDung),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: FoodGoTheme.background,
      appBar: AppBar(
        title: const Text('Tin nhắn'),
        actions: [
          IconButton(
            tooltip: 'Tải lại',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: taiLai,
          ),
        ],
      ),
      body: noiDung,
    );
  }
}

class ManHinhPhongChat extends StatefulWidget {
  final int maCuaHang;
  final String tieuDe;
  final int? maDoiTac;
  final int? maDonHang;
  final bool laChuQuan;
  final String? anhDoiTac;

  const ManHinhPhongChat({
    super.key,
    required this.maCuaHang,
    required this.tieuDe,
    this.maDoiTac,
    this.maDonHang,
    this.laChuQuan = false,
    this.anhDoiTac,
  });

  @override
  State<ManHinhPhongChat> createState() => _ManHinhPhongChatState();
}

class _ManHinhPhongChatState extends State<ManHinhPhongChat> {
  static const _mauCam = FoodGoTheme.primary;
  final _api = TuongTacApiService();
  final _nhap = TextEditingController();
  final _cuon = ScrollController();

  bool _dangTai = true;
  bool _dangGui = false;
  String? _loi;
  String? _anhDoiTac;
  String? _vaiTroDoiTac;
  List<Map<String, dynamic>> _tinNhan = [];

  @override
  void initState() {
    super.initState();
    _anhDoiTac = widget.anhDoiTac;
    _tai();
  }

  @override
  void dispose() {
    _nhap.dispose();
    _cuon.dispose();
    super.dispose();
  }

  IconData _iconDoiTac(String? vaiTro) => switch (vaiTro) {
    'CHU_CUA_HANG' => Icons.storefront_rounded,
    'SHIPPER' => Icons.delivery_dining_rounded,
    _ => Icons.person_rounded,
  };

  Future<void> _tai() async {
    setState(() {
      _dangTai = true;
      _loi = null;
    });
    try {
      final data = await _api.lichSuTinNhan(
        widget.maCuaHang,
        maDoiTac: widget.maDoiTac,
        maDonHang: widget.maDonHang,
      );
      if (!mounted) return;
      final raw = data['tinNhan'];
      final list = raw is List
          ? raw
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList()
          : <Map<String, dynamic>>[];
      setState(() {
        _tinNhan = list;
        final anhTuApi = data['anhDoiTac']?.toString().trim();
        if (anhTuApi != null && anhTuApi.isNotEmpty) {
          _anhDoiTac = anhTuApi;
        }
        _vaiTroDoiTac = data['vaiTroDoiTac']?.toString();
        _dangTai = false;
      });
      _cuonCuoi();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loi = e.toString();
        _dangTai = false;
      });
    }
  }

  void _cuonCuoi() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_cuon.hasClients) {
        _cuon.jumpTo(_cuon.position.maxScrollExtent);
      }
    });
  }

  Future<void> _gui() async {
    final text = _nhap.text.trim();
    if (text.isEmpty || _dangGui) return;
    setState(() => _dangGui = true);
    try {
      final moi = await _api.guiTinNhan(
        maCuaHang: widget.maCuaHang,
        maNguoiNhan: widget.maDoiTac,
        maDonHang: widget.maDonHang,
        noiDung: text,
      );
      if (!mounted) return;
      _nhap.clear();
      setState(() {
        _tinNhan.add(moi);
        _dangGui = false;
      });
      _cuonCuoi();
    } catch (e) {
      if (!mounted) return;
      setState(() => _dangGui = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  String _gio(dynamic raw) {
    final s = raw?.toString() ?? '';
    if (s.length >= 16) return s.substring(11, 16);
    return s;
  }

  @override
  Widget build(BuildContext context) {
    final tenVaiTro = switch (_vaiTroDoiTac) {
      'CHU_CUA_HANG' => 'Cửa hàng FoodGo',
      'SHIPPER' => 'Tài xế giao hàng',
      'KHACH_HANG' => 'Khách hàng',
      _ => 'Trò chuyện FoodGo',
    };

    return Scaffold(
      backgroundColor: FoodGoTheme.background,
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            AnhDaiDienChung(
              url: _anhDoiTac,
              ten: widget.tieuDe,
              radius: 19,
              iconMacDinh: _iconDoiTac(_vaiTroDoiTac),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.tieuDe,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: FoodGoTheme.ink,
                    ),
                  ),
                  Text(
                    tenVaiTro,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: FoodGoTheme.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Tải tin mới',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _tai,
          ),
        ],
      ),
      body: Column(
        children: [
          if (widget.maDonHang != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: FoodGoTheme.primarySoft,
                border: Border(
                  bottom: BorderSide(
                    color: FoodGoTheme.primaryBorder.withValues(alpha: 0.7),
                  ),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.receipt_long_rounded,
                    size: 16,
                    color: _mauCam,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'Đang trao đổi về Đơn hàng #${widget.maDonHang}',
                      style: const TextStyle(
                        color: _mauCam,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: _dangTai
                ? const Center(child: CircularProgressIndicator(color: _mauCam))
                : _loi != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_loi!, textAlign: TextAlign.center),
                          const SizedBox(height: 10),
                          FilledButton(
                            onPressed: _tai,
                            child: const Text('Thử lại'),
                          ),
                        ],
                      ),
                    ),
                  )
                : _tinNhan.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.waving_hand_rounded,
                            size: 42,
                            color: _mauCam,
                          ),
                          SizedBox(height: 10),
                          Text(
                            'Hãy gửi tin nhắn đầu tiên để bắt đầu trao đổi.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: FoodGoTheme.inkMuted,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: _cuon,
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                    itemCount: _tinNhan.length,
                    itemBuilder: (_, i) {
                      final m = _tinNhan[i];
                      final cuaToi = m['laCuaToi'] == true;
                      final anhGui = m['anhNguoiGui'] ?? _anhDoiTac;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          mainAxisAlignment: cuaToi
                              ? MainAxisAlignment.end
                              : MainAxisAlignment.start,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            if (!cuaToi) ...[
                              AnhDaiDienChung(
                                url: anhGui,
                                ten:
                                    m['tenNguoiGui']?.toString() ??
                                    widget.tieuDe,
                                radius: 14,
                                iconMacDinh: _iconDoiTac(_vaiTroDoiTac),
                              ),
                              const SizedBox(width: 8),
                            ],
                            Flexible(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                constraints: BoxConstraints(
                                  maxWidth:
                                      MediaQuery.of(context).size.width * 0.72,
                                ),
                                decoration: BoxDecoration(
                                  gradient: cuaToi
                                      ? FoodGoTheme.buttonGradient
                                      : null,
                                  color: cuaToi ? null : Colors.white,
                                  borderRadius: BorderRadius.only(
                                    topLeft: const Radius.circular(18),
                                    topRight: const Radius.circular(18),
                                    bottomLeft: Radius.circular(
                                      cuaToi ? 18 : 5,
                                    ),
                                    bottomRight: Radius.circular(
                                      cuaToi ? 5 : 18,
                                    ),
                                  ),
                                  boxShadow: FoodGoTheme.softShadow,
                                ),
                                child: Column(
                                  crossAxisAlignment: cuaToi
                                      ? CrossAxisAlignment.end
                                      : CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      m['noiDung']?.toString() ?? '',
                                      style: TextStyle(
                                        color: cuaToi
                                            ? Colors.white
                                            : FoodGoTheme.ink,
                                        fontSize: 14.5,
                                        height: 1.35,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _gio(m['thoiGianGui']),
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: cuaToi
                                            ? Colors.white.withValues(
                                                alpha: 0.78,
                                              )
                                            : FoodGoTheme.inkSubtle,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: FoodGoTheme.navShadow,
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 9, 10, 9),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _nhap,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _gui(),
                        maxLength: 1000,
                        decoration: FoodGoTheme.inputDecoration(
                          hintText: 'Nhập tin nhắn...',
                          radius: 24,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 11,
                          ),
                        ).copyWith(counterText: ''),
                      ),
                    ),
                    const SizedBox(width: 8),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: FoodGoTheme.buttonGradient,
                        shape: BoxShape.circle,
                        boxShadow: FoodGoTheme.brandShadow(
                          alpha: 0.25,
                          blur: 10,
                        ),
                      ),
                      child: IconButton(
                        onPressed: _dangGui ? null : _gui,
                        icon: _dangGui
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(
                                Icons.send_rounded,
                                color: Colors.white,
                                size: 20,
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
