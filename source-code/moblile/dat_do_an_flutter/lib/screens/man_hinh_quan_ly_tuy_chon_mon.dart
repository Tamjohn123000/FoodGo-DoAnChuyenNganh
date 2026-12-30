import 'package:material_ui/material_ui.dart';

import '../services/tuy_chon_mon_an_api_service.dart';
import '../services/mon_an_api_service.dart';

class ManHinhQuanLyTuyChonMon extends StatefulWidget {
  final int maMonAn;
  final String tenMon;
  const ManHinhQuanLyTuyChonMon({
    super.key,
    required this.maMonAn,
    required this.tenMon,
  });
  @override
  State<ManHinhQuanLyTuyChonMon> createState() => _State();
}

class _State extends State<ManHinhQuanLyTuyChonMon> {
  final api = TuyChonMonAnApiService();
  Map<String, dynamic> data = {};
  bool busy = true;
  String? error;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final r = await api.goi(widget.maMonAn, quanLy: true);
      if (mounted) {
        setState(() {
          data = r;
          busy = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          error = '$e';
          busy = false;
        });
      }
    }
  }

  Future<void> edit(
    String type, {
    Map<String, dynamic>? old,
    int? group,
  }) async {
    final x = old ?? {};
    final isGroup = type == 'nhom-topping';
    final isSize = type == 'khau-phan';
    final nameKey = isGroup
        ? 'tenNhom'
        : isSize
        ? 'tenKhauPhan'
        : 'tenTopping';
    final priceKey = isSize ? 'gia' : 'giaThem';
    final idKey = isGroup
        ? 'maNhomTopping'
        : isSize
        ? 'maKhauPhan'
        : 'maTopping';
    final activeKey = isGroup ? 'dangHoatDong' : 'dangBan';
    String name = '${x[nameKey] ?? ''}',
        price = '${x[priceKey] ?? 0}',
        order = '${x['thuTu'] ?? 0}';
    bool active = x[activeKey] != false, def = x['macDinh'] == true;
    final form = GlobalKey<FormState>();
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          title: Text(old == null ? 'Thêm tùy chọn' : 'Sửa tùy chọn'),
          content: SingleChildScrollView(
            child: Form(
              key: form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    initialValue: name,
                    decoration: const InputDecoration(labelText: 'Tên'),
                    onChanged: (v) => name = v,
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Nhập tên' : null,
                  ),
                  if (!isGroup)
                    TextFormField(
                      initialValue: price,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Giá (đ)'),
                      onChanged: (v) => price = v,
                      validator: (v) =>
                          num.tryParse(v ?? '') == null || num.parse(v!) < 0
                          ? 'Giá không hợp lệ'
                          : null,
                    ),
                  TextFormField(
                    initialValue: order,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Thứ tự'),
                    onChanged: (v) => order = v,
                    validator: (v) =>
                        int.tryParse(v ?? '') == null || int.parse(v!) < 0
                        ? 'Thứ tự không hợp lệ'
                        : null,
                  ),
                  SwitchListTile(
                    title: const Text('Hoạt động'),
                    value: active,
                    onChanged: (v) => update(() {
                      active = v;
                      if (!v) {
                        def = false;
                      }
                    }),
                  ),
                  if (isSize)
                    SwitchListTile(
                      title: const Text('Mặc định'),
                      value: def,
                      onChanged: active ? (v) => update(() => def = v) : null,
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) {
                  Navigator.pop(ctx, {
                    idKey: x[idKey],
                    nameKey: name.trim(),
                    activeKey: active,
                    'thuTu': int.parse(order),
                    if (!isGroup) priceKey: num.parse(price),
                    if (isSize) 'macDinh': def,
                    if (isGroup) 'soLuongToiThieu': 0,
                    if (isGroup) 'soLuongToiDa': 1,
                  });
                }
              },
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
    if (result == null || !mounted) {
      return;
    }
    setState(() => busy = true);
    try {
      await api.goi(
        widget.maMonAn,
        quanLy: true,
        path: group == null ? '/$type' : '/nhom-topping/$group/topping',
        body: result,
      );
      if (mounted) {
        await load();
      }
    } catch (e) {
      if (mounted) {
        setState(() => busy = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.tenMon)),
    body: busy
        ? const Center(child: CircularProgressIndicator())
        : error != null
        ? Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(error!),
                TextButton(onPressed: load, child: const Text('Thử lại')),
              ],
            ),
          )
        : ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Khẩu phần',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => edit('khau-phan'),
                    child: const Text('+ Thêm'),
                  ),
                ],
              ),
              ...dsTuyChon(data['khauPhan']).map(
                (x) => ListTile(
                  title: Text('${x['tenKhauPhan']}'),
                  subtitle: Text(
                    '${giaTienVietNam(x['gia'])} · ${x['dangBan'] == true ? 'Đang bán' : 'Ngừng bán'} ${x['macDinh'] == true ? '· Mặc định' : ''}',
                  ),
                  trailing: const Icon(Icons.edit),
                  onTap: () => edit('khau-phan', old: x),
                ),
              ),
              const Divider(),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Nhóm topping',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => edit('nhom-topping'),
                    child: const Text('+ Thêm nhóm'),
                  ),
                ],
              ),
              ...dsTuyChon(data['nhomTopping']).map(
                (g) => Card(
                  child: Column(
                    children: [
                      ListTile(
                        title: Text('${g['tenNhom']}'),
                        subtitle: Text(
                          'Không giới hạn lựa chọn · ${g['dangHoatDong'] == true ? 'Hoạt động' : 'Đã tắt'}',
                        ),
                        trailing: const Icon(Icons.edit),
                        onTap: () => edit('nhom-topping', old: g),
                      ),
                      ...dsTuyChon(g['topping']).map(
                        (t) => ListTile(
                          title: Text('${t['tenTopping']}'),
                          subtitle: Text(
                            '${giaTienVietNam(t['giaThem'])} · ${t['dangBan'] == true ? 'Đang bán' : 'Ngừng bán'}',
                          ),
                          onTap: () => edit(
                            'topping',
                            old: t,
                            group: (g['maNhomTopping'] as num).toInt(),
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => edit(
                          'topping',
                          group: (g['maNhomTopping'] as num).toInt(),
                        ),
                        child: const Text('+ Thêm topping'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
  );
}
