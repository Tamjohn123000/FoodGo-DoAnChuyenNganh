import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../services/quan_tri_vien_api_service.dart';

class ManHinhDanhMucHeThong extends StatefulWidget {
  const ManHinhDanhMucHeThong({super.key});

  @override
  State<ManHinhDanhMucHeThong> createState() => _ManHinhDanhMucHeThongState();
}

class _ManHinhDanhMucHeThongState extends State<ManHinhDanhMucHeThong> {
  static const Color _cam = Color(0xFFFF5A2C);
  static const Color _nen = Color(0xFFF4F6FA);
  static const Color _chuDam = Color(0xFF1F2430);

  final _api = QuanTriVienApiService();
  final _searchCtrl = TextEditingController();

  bool _loading = false;
  String? _error;
  String _tuKhoa = '';
  List<Map<String, dynamic>> _danhSach = [];

  @override
  void initState() {
    super.initState();
    _taiDanhSach();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _taiDanhSach() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await _api.danhSachDanhMucHeThong();
      if (!mounted) return;
      setState(() => _danhSach = list);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  List<Map<String, dynamic>> get _dsLoc {
    final q = _tuKhoa.trim().toLowerCase();
    if (q.isEmpty) return _danhSach;
    return _danhSach.where((item) {
      final ten = (item['tenDanhMuc']?.toString() ?? '').toLowerCase();
      final moTa = (item['moTa']?.toString() ?? '').toLowerCase();
      return ten.contains(q) || moTa.contains(q);
    }).toList();
  }

  int _goiYThuTuTiepTheo() {
    var maxVal = 0;
    for (final item in _danhSach) {
      final v = (item['thuTu'] as num?)?.toInt() ?? 0;
      if (v > maxVal) maxVal = v;
    }
    return maxVal + 1;
  }

  Future<void> _moFormDanhMuc({Map<String, dynamic>? item}) async {
    final laSua = item != null;
    final maDanhMuc = (item?['maDanhMuc'] as num?)?.toInt();

    final tenCtrl = TextEditingController(
      text: item?['tenDanhMuc']?.toString() ?? '',
    );
    final moTaCtrl = TextEditingController(
      text: item?['moTa']?.toString() ?? '',
    );
    final thuTuCtrl = TextEditingController(
      text: laSua
          ? '${(item['thuTu'] as num?)?.toInt() ?? 0}'
          : '${_goiYThuTuTiepTheo()}',
    );

    String? loiForm;
    bool dangLuu = false;

    final daLuu = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _cam.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  laSua ? Icons.edit_rounded : Icons.category_rounded,
                  color: _cam,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  laSua ? 'Sửa danh mục hệ thống' : 'Thêm danh mục hệ thống',
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: _chuDam,
                  ),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (loiForm != null) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFFECACA)),
                    ),
                    child: Text(
                      loiForm!,
                      style: const TextStyle(
                        color: Color(0xFFB91C1C),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: tenCtrl,
                  maxLength: 100,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: 'Tên danh mục *',
                    hintText: 'VD: Cơm, Trà sữa, Bún - Phở...',
                    filled: true,
                    fillColor: _nen,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: _cam, width: 1.4),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: moTaCtrl,
                  maxLines: 2,
                  maxLength: 255,
                  decoration: InputDecoration(
                    labelText: 'Mô tả ngắn (không bắt buộc)',
                    hintText: 'Mô tả nhóm món hiển thị trên Trang chủ...',
                    filled: true,
                    fillColor: _nen,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: _cam, width: 1.4),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: thuTuCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    labelText: 'Thứ tự hiển thị',
                    hintText: 'Số nhỏ hiển thị trước (VD: 1, 2, 3...)',
                    filled: true,
                    fillColor: _nen,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: _cam, width: 1.4),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: dangLuu ? null : () => Navigator.of(ctx).pop(false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _cam),
              onPressed: dangLuu
                  ? null
                  : () async {
                      final ten = tenCtrl.text.trim();
                      if (ten.isEmpty) {
                        setStateDialog(
                          () => loiForm = 'Vui lòng nhập tên danh mục.',
                        );
                        return;
                      }
                      final thuTu = int.tryParse(thuTuCtrl.text.trim()) ?? 0;

                      setStateDialog(() {
                        dangLuu = true;
                        loiForm = null;
                      });
                      try {
                        if (laSua && maDanhMuc != null) {
                          await _api.suaDanhMucHeThong(
                            maDanhMuc,
                            tenDanhMuc: ten,
                            moTa: moTaCtrl.text.trim(),
                            thuTu: thuTu,
                          );
                        } else {
                          await _api.themDanhMucHeThong(
                            tenDanhMuc: ten,
                            moTa: moTaCtrl.text.trim(),
                            thuTu: thuTu,
                          );
                        }
                        if (ctx.mounted) {
                          Navigator.of(ctx).pop(true);
                        }
                      } catch (e) {
                        if (ctx.mounted) {
                          setStateDialog(() {
                            dangLuu = false;
                            loiForm = e
                                .toString()
                                .replaceFirst('Exception: ', '');
                          });
                        }
                      }
                    },
              child: dangLuu
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(laSua ? 'Lưu thay đổi' : 'Thêm mới'),
            ),
          ],
        ),
      ),
    );

    tenCtrl.dispose();
    moTaCtrl.dispose();
    thuTuCtrl.dispose();

    if (daLuu == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            laSua
                ? 'Đã cập nhật danh mục hệ thống.'
                : 'Đã thêm danh mục hệ thống mới.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      await _taiDanhSach();
    }
  }

  Future<void> _xacNhanXoa(Map<String, dynamic> item) async {
    final id = (item['maDanhMuc'] as num?)?.toInt();
    if (id == null) return;
    final ten = item['tenDanhMuc']?.toString() ?? 'danh mục này';
    final soMon = (item['soMonAn'] as num?)?.toInt() ?? 0;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Xác nhận xóa danh mục'),
        content: Text(
          soMon > 0
              ? 'Danh mục "$ten" hiện có $soMon món ăn liên kết nên không thể xóa trực tiếp. Bạn vẫn muốn kiểm tra lại trên máy chủ?'
              : 'Bạn có chắc muốn xóa danh mục hệ thống "$ten"? Thao tác này không thể hoàn tác.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _loading = true);
    try {
      await _api.xoaDanhMucHeThong(id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Đã xóa danh mục "$ten".'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      await _taiDanhSach();
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Widget _theDanhMuc(Map<String, dynamic> item) {
    final ten = item['tenDanhMuc']?.toString().trim() ?? '—';
    final moTa = item['moTa']?.toString().trim() ?? '';
    final thuTu = (item['thuTu'] as num?)?.toInt() ?? 0;
    final soMon = (item['soMonAn'] as num?)?.toInt() ?? 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFFFFF1EC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _cam.withValues(alpha: 0.28)),
            ),
            child: Text(
              '#$thuTu',
              style: const TextStyle(
                color: _cam,
                fontWeight: FontWeight.w900,
                fontSize: 13.5,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ten,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: _chuDam,
                  ),
                ),
                if (moTa.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    moTa,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Colors.black54,
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'Danh mục Trang chủ',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF2563EB),
                        ),
                      ),
                    ),
                    if (soMon > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: _nen,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '$soMon món liên kết',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Colors.black54,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Sửa danh mục',
            icon: const Icon(Icons.edit_outlined, color: Color(0xFF2563EB)),
            onPressed: _loading ? null : () => _moFormDanhMuc(item: item),
          ),
          IconButton(
            tooltip: 'Xóa danh mục',
            icon: const Icon(
              Icons.delete_outline_rounded,
              color: Color(0xFFDC2626),
            ),
            onPressed: _loading ? null : () => _xacNhanXoa(item),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ds = _dsLoc;

    return Scaffold(
      backgroundColor: _nen,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: _chuDam,
        elevation: 0,
        scrolledUnderElevation: 1,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Danh mục hệ thống',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 17,
                color: _chuDam,
              ),
            ),
            Text(
              'Bộ lọc hiển thị trên Trang chủ khách hàng',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                color: Colors.black54,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Làm mới',
            onPressed: _loading ? null : _taiDanhSach,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _cam,
        foregroundColor: Colors.white,
        onPressed: _loading ? null : () => _moFormDanhMuc(),
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Thêm danh mục',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF5F2),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _cam.withValues(alpha: 0.25)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        color: _cam,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Tổng ${_danhSach.length} danh mục chuẩn (MaCuaHang = NULL), tách biệt với thực đơn riêng của từng cửa hàng.',
                          style: const TextStyle(
                            fontSize: 12.2,
                            color: _chuDam,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _tuKhoa = v),
                  decoration: InputDecoration(
                    hintText: 'Tìm nhanh danh mục hệ thống...',
                    hintStyle: const TextStyle(
                      fontSize: 13,
                      color: Colors.black45,
                    ),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: _cam,
                      size: 21,
                    ),
                    suffixIcon: _tuKhoa.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _tuKhoa = '');
                            },
                            icon: const Icon(Icons.close_rounded, size: 19),
                          )
                        : null,
                    filled: true,
                    fillColor: _nen,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: _cam, width: 1.4),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading && _danhSach.isEmpty
                ? const Center(child: CircularProgressIndicator(color: _cam))
                : _error != null && _danhSach.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            size: 46,
                            color: Colors.redAccent,
                          ),
                          const SizedBox(height: 12),
                          Text(_error!, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: _cam,
                            ),
                            onPressed: _taiDanhSach,
                            child: const Text('Thử lại'),
                          ),
                        ],
                      ),
                    ),
                  )
                : RefreshIndicator(
                    color: _cam,
                    onRefresh: _taiDanhSach,
                    child: ds.isEmpty
                        ? ListView(
                            children: [
                              const SizedBox(height: 90),
                              const Icon(
                                Icons.category_outlined,
                                size: 58,
                                color: Colors.black26,
                              ),
                              const SizedBox(height: 12),
                              Center(
                                child: Text(
                                  _tuKhoa.isNotEmpty
                                      ? 'Không tìm thấy danh mục phù hợp với "$_tuKhoa".'
                                      : 'Chưa có danh mục hệ thống nào.\nNhấn "Thêm danh mục" để khởi tạo.',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.black54,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ],
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(14, 12, 14, 90),
                            itemCount: ds.length,
                            itemBuilder: (_, i) => _theDanhMuc(ds[i]),
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}
