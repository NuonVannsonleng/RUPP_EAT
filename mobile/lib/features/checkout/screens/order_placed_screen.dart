import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/ticket.dart';
import '../../../shell/customer_shell.dart';
import '../../orders/models/order.dart';
import '../../orders/screens/order_detail_screen.dart';

class OrderPlacedScreen extends StatelessWidget {
  const OrderPlacedScreen({super.key, required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
                child: Ticket(
                  printing: true,
                  stub: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 26, 20, 24),
                    child: Column(children: [
                      PopIn(from: 0.2, child: Icon(Icons.check_circle_rounded, size: 68, color: AppColors.gold)),
                      const SizedBox(height: 12),
                      const Text('Order placed', style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text('${order.storeName ?? 'The store'} will confirm your order shortly.', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
                    ]),
                  ),
                  slip: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
                    child: Column(children: [
                      if (order.pickupCode != null) ...[
                        Text('Pickup code', style: TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.w600)),
                        RollingCode(order.pickupCode!, style: TextStyle(fontSize: 48, fontWeight: FontWeight.w900, letterSpacing: 8, height: 1.2, color: AppColors.primary)),
                        const Divider(height: 28),
                      ],
                      _row('Order number', order.number),
                      _row('Total', money(order.total)),
                      _row('Pick up at', order.storeName ?? ''),
                    ]),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
            child: Column(children: [
              GradientButton(
                label: 'Track my order',
                onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => OrderDetailScreen(orderId: order.id))),
              ),
              const SizedBox(height: 6),
              TextButton(onPressed: () => goToTab(context, CustomerTab.home), child: const Text('Back to home')),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _row(String a, String b) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Text(a, style: TextStyle(color: AppColors.textMuted)),
          const SizedBox(width: 12),
          Expanded(child: Text(b, textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700))),
        ]),
      );
}
