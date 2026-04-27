import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:swiftrun/common/routes/route.dart';
import 'package:swiftrun/common/styles/colors.dart';

class BookingConfirmedPage extends StatefulWidget {
  const BookingConfirmedPage({super.key});

  @override
  State<BookingConfirmedPage> createState() => _BookingConfirmedPageState();
}

class _BookingConfirmedPageState extends State<BookingConfirmedPage>
    with TickerProviderStateMixin {
  late final AnimationController _circleCtrl;
  late final Animation<double> _circleScale;

  late final AnimationController _checkCtrl;
  late final Animation<double> _checkProgress;

  late final AnimationController _ring1Ctrl;
  late final Animation<double> _ring1Scale;
  late final Animation<double> _ring1Opacity;

  late final AnimationController _ring2Ctrl;
  late final Animation<double> _ring2Scale;
  late final Animation<double> _ring2Opacity;

  late final AnimationController _contentCtrl;
  late final Animation<double> _contentOpacity;
  late final Animation<Offset> _contentSlide;

  late final String _orderRef;

  @override
  void initState() {
    super.initState();

    _orderRef =
        'SWR${DateTime.now().millisecondsSinceEpoch % 100000}'.padLeft(5, '0');

    _circleCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 700));
    _circleScale =
        CurvedAnimation(parent: _circleCtrl, curve: Curves.elasticOut);

    _checkCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 500));
    _checkProgress =
        CurvedAnimation(parent: _checkCtrl, curve: Curves.easeInOut);

    _ring1Ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 800));
    _ring1Scale = Tween<double>(begin: 1.0, end: 1.8)
        .animate(CurvedAnimation(parent: _ring1Ctrl, curve: Curves.easeOut));
    _ring1Opacity = Tween<double>(begin: 0.55, end: 0.0)
        .animate(CurvedAnimation(parent: _ring1Ctrl, curve: Curves.easeOut));

    _ring2Ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900));
    _ring2Scale = Tween<double>(begin: 1.0, end: 2.2)
        .animate(CurvedAnimation(parent: _ring2Ctrl, curve: Curves.easeOut));
    _ring2Opacity = Tween<double>(begin: 0.30, end: 0.0)
        .animate(CurvedAnimation(parent: _ring2Ctrl, curve: Curves.easeOut));

    _contentCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 550));
    _contentOpacity =
        CurvedAnimation(parent: _contentCtrl, curve: Curves.easeIn);
    _contentSlide = Tween<Offset>(
            begin: const Offset(0, 0.25), end: Offset.zero)
        .animate(
            CurvedAnimation(parent: _contentCtrl, curve: Curves.easeOutCubic));

    _runSequence();
  }

  Future<void> _runSequence() async {
    await Future.delayed(const Duration(milliseconds: 180));
    if (!mounted) return;

    _ring1Ctrl.forward();
    Future.delayed(const Duration(milliseconds: 150),
        () { if (mounted) _ring2Ctrl.forward(); });
    await _circleCtrl.forward();
    if (!mounted) return;

    await _checkCtrl.forward();
    if (!mounted) return;

    await _contentCtrl.forward();
  }

  @override
  void dispose() {
    _circleCtrl.dispose();
    _checkCtrl.dispose();
    _ring1Ctrl.dispose();
    _ring2Ctrl.dispose();
    _contentCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 28.w),
          child: Column(
            children: [
              const Spacer(flex: 3),

              _buildCheckCircle(),

              SizedBox(height: 38.h),

              SlideTransition(
                position: _contentSlide,
                child: FadeTransition(
                  opacity: _contentOpacity,
                  child: Column(
                    children: [
                      Text(
                        'Request Placed!',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 24.sp,
                          fontWeight: FontWeight.bold,
                          color: Colors.black,
                        ),
                      ),
                      SizedBox(height: 10.h),
                      Text(
                        'Your delivery request has been sent',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 15.sp, color: Colors.grey[600]),
                      ),
                      SizedBox(height: 6.h),
                      Text(
                        'A nearby driver will accept your request shortly.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 13.sp, color: Colors.grey[400]),
                      ),
                    ],
                  ),
                ),
              ),

              SizedBox(height: 32.h),

              FadeTransition(
                opacity: _contentOpacity,
                child: Container(
                  padding: EdgeInsets.symmetric(
                      horizontal: 20.w, vertical: 13.h),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF5F7FB),
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(color: const Color(0xFFE5E7EB)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.receipt_long_rounded,
                          color: AppColor.primaryColor, size: 18.w),
                      SizedBox(width: 10.w),
                      Text(
                        'Order ref: #$_orderRef',
                        style: TextStyle(
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w600,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const Spacer(flex: 4),

              FadeTransition(
                opacity: _contentOpacity,
                child: GestureDetector(
                  onTap: () => Get.offAllNamed(AppRoutes.dashboard),
                  child: Container(
                    width: double.infinity,
                    padding: EdgeInsets.symmetric(vertical: 16.h),
                    decoration: BoxDecoration(
                      color: AppColor.primaryColor,
                      borderRadius: BorderRadius.circular(30.r),
                    ),
                    child: Text(
                      'Back to Home',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15.sp,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),

              SizedBox(height: 32.h),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCheckCircle() {
    return SizedBox(
      width: 160.w,
      height: 160.w,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: _ring2Ctrl,
            builder: (_, __) => Transform.scale(
              scale: _ring2Scale.value,
              child: Opacity(
                opacity: _ring2Opacity.value,
                child: Container(
                  width: 110.w,
                  height: 110.w,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColor.primaryColor,
                      width: 2,
                    ),
                  ),
                ),
              ),
            ),
          ),
          AnimatedBuilder(
            animation: _ring1Ctrl,
            builder: (_, __) => Transform.scale(
              scale: _ring1Scale.value,
              child: Opacity(
                opacity: _ring1Opacity.value,
                child: Container(
                  width: 110.w,
                  height: 110.w,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColor.primaryColor,
                      width: 2.5,
                    ),
                  ),
                ),
              ),
            ),
          ),
          ScaleTransition(
            scale: _circleScale,
            child: Container(
              width: 110.w,
              height: 110.w,
              decoration: BoxDecoration(
                color: AppColor.primaryColor,
                shape: BoxShape.circle,
              ),
              child: AnimatedBuilder(
                animation: _checkProgress,
                builder: (_, __) => CustomPaint(
                  painter: _CheckmarkPainter(progress: _checkProgress.value),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CheckmarkPainter extends CustomPainter {
  final double progress;
  const _CheckmarkPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    if (progress == 0) return;
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = size.width * 0.075
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final path = Path()
      ..moveTo(size.width * 0.24, size.height * 0.52)
      ..lineTo(size.width * 0.44, size.height * 0.70)
      ..lineTo(size.width * 0.76, size.height * 0.33);

    for (final metric in path.computeMetrics()) {
      canvas.drawPath(
        metric.extractPath(0, metric.length * progress),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_CheckmarkPainter old) => old.progress != progress;
}
