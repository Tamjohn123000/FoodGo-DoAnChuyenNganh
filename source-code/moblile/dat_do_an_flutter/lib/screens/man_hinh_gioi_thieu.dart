import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

class OnboardingScreen extends StatefulWidget {
  final VoidCallback onFinish;

  const OnboardingScreen({super.key, required this.onFinish});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();

  int _page = 0;

  final List<_OnboardingData> _pages = const [
    _OnboardingData(
      stepLabel: '01 / 03',
      eyebrow: 'KHÁM PHÁ ẨM THỰC',
      title: 'Khám phá món ngon',
      description:
          'Hàng loạt lựa chọn hấp dẫn từ những quán ăn được yêu thích ngay quanh bạn.',
      icon: Icons.restaurant_rounded,
      image: 'assets/images/kham_pha_mon_ngon.jpg',
    ),
    _OnboardingData(
      stepLabel: '02 / 03',
      eyebrow: 'TIỆN LỢI MỖI NGÀY',
      title: 'Đặt món thật nhanh',
      description:
          'Chọn món, lưu voucher giảm giá và xác nhận đơn chỉ trong vài thao tác chạm.',
      icon: Icons.shopping_bag_rounded,
      image: 'assets/images/dat_mon_nhanh.jpg',
    ),
    _OnboardingData(
      stepLabel: '03 / 03',
      eyebrow: 'MINH BẠCH & NHANH CHÓNG',
      title: 'Theo dõi thời gian thực',
      description:
          'Biết rõ trạng thái món ăn từ lúc quán xác nhận đến khi shipper giao tận cửa.',
      icon: Icons.delivery_dining_rounded,
      image: 'assets/images/theo_doi_giao_hang.jpg',
    ),
  ];

  void _tiepTuc() {
    if (_page == _pages.length - 1) {
      widget.onFinish();
      return;
    }

    _controller.nextPage(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final laTrangCuoi = _page == _pages.length - 1;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          // Soft warm accent glow at top
          Positioned(
            top: -90,
            right: -70,
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    FoodGoTheme.primary.withValues(alpha: 0.12),
                    FoodGoTheme.primary.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
              child: Column(
                children: [
                  Row(
                    children: [
                      const FoodGoLogoMark(
                        size: 38,
                        showBadge: false,
                        showShadow: false,
                      ),
                      const SizedBox(width: 10),
                      const Text(
                        'FoodGo',
                        style: TextStyle(
                          color: FoodGoTheme.primary,
                          fontSize: 23,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.8,
                        ),
                      ),
                      const Spacer(),
                      InkWell(
                        onTap: widget.onFinish,
                        borderRadius: BorderRadius.circular(FoodGoTheme.rPill),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: FoodGoTheme.surfaceAlt,
                            borderRadius: BorderRadius.circular(
                              FoodGoTheme.rPill,
                            ),
                          ),
                          child: const Text(
                            'Bỏ qua',
                            style: TextStyle(
                              color: FoodGoTheme.inkMuted,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Expanded(
                    child: PageView.builder(
                      controller: _controller,
                      itemCount: _pages.length,
                      onPageChanged: (trang) {
                        setState(() => _page = trang);
                      },
                      itemBuilder: (context, index) {
                        return _xayDungNoiDung(_pages[index]);
                      },
                    ),
                  ),
                  const SizedBox(height: 14),
                  // Dot indicators
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      _pages.length,
                      (index) {
                        final active = index == _page;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOutCubic,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: active ? 28 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            gradient: active ? FoodGoTheme.buttonGradient : null,
                            color: active ? null : FoodGoTheme.border,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 22),
                  FoodGoGradientButton(
                    label: laTrangCuoi ? 'Bắt đầu ngay' : 'Tiếp tục',
                    trailingIcon: laTrangCuoi
                        ? Icons.arrow_forward_rounded
                        : Icons.chevron_right_rounded,
                    onPressed: _tiepTuc,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _xayDungNoiDung(_OnboardingData item) {
    return Column(
      children: [
        Expanded(
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: FoodGoTheme.primarySoft,
              borderRadius: BorderRadius.circular(30),
              boxShadow: FoodGoTheme.cardShadow,
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  item.image,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return const Center(
                      child: Icon(
                        Icons.restaurant_rounded,
                        color: FoodGoTheme.primary,
                        size: 76,
                      ),
                    );
                  },
                ),
                // Soft bottom scrim for contrast
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x18000000),
                        Colors.transparent,
                        Color(0x8816110D),
                      ],
                      stops: [0.0, 0.45, 1.0],
                    ),
                  ),
                ),
                // Step pill top-left
                Positioned(
                  top: 16,
                  left: 16,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(FoodGoTheme.rPill),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Text(
                      item.stepLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                ),
                // Compact floating icon badge (doesn't obscure photo)
                Positioned(
                  left: 18,
                  bottom: 18,
                  child: Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      gradient: FoodGoTheme.brandGradient,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.8),
                        width: 2.2,
                      ),
                      boxShadow: FoodGoTheme.brandShadow(alpha: 0.35, blur: 14),
                    ),
                    child: Icon(item.icon, size: 30, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: FoodGoTheme.primarySoft,
            borderRadius: BorderRadius.circular(FoodGoTheme.rPill),
          ),
          child: Text(
            item.eyebrow,
            style: const TextStyle(
              color: FoodGoTheme.primary,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.0,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          item.title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: FoodGoTheme.ink,
            fontSize: 28,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.7,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            item.description,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: FoodGoTheme.inkMuted,
              fontSize: 14.5,
              height: 1.55,
            ),
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _OnboardingData {
  final String stepLabel;
  final String eyebrow;
  final String title;
  final String description;
  final IconData icon;
  final String image;

  const _OnboardingData({
    required this.stepLabel,
    required this.eyebrow,
    required this.title,
    required this.description,
    required this.icon,
    required this.image,
  });
}
