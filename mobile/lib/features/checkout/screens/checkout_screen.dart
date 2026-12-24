import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../cart/providers/cart_provider.dart';
import '../../orders/data/order_repository.dart';
import '../../stores/data/catalog_repository.dart';
import 'order_placed_screen.dart';
import 'payment_screen.dart';

/// 1. Pickup details  2. Confirm order  3. Payment method (cash, KHQR or card)  → Place order
class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  // One key per checkout attempt: retries / double taps return the same order.
  final String _idempotencyKey = List.generate(16, (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0')).join();

  PublicSettings? _settings;
  bool _loadingSetup = true;
  String? _setupError;

  String _pay = 'cash'; // cash | khqr | card
  final _note = TextEditingController();
  bool _placing = false;

  @override
  void initState() {
    super.initState();
    _setup();
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _setup() async {
    setState(() {
      _loadingSetup = true;
      _setupError = null;
    });
    final repo = context.read<CatalogRepository>();
    try {
      _settings = await repo.settings();
    } on ApiException catch (e) {
      _setupError = e.message;
    } finally {
      if (mounted) setState(() => _loadingSetup = false);
    }
  }

  Future<void> _placeOrder() async {
    setState(() => _placing = true);
    try {
      final order = await context.read<OrderRepository>().place({
        'payment_method': _pay == 'cash' ? 'cash_on_pickup' : _pay,
        'customer_note': _note.text.trim(),
      }, _idempotencyKey);
      if (!mounted) return;
      context.read<CartProvider>().resetLocal();
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => order.needsPayment ? PaymentScreen(order: order) : OrderPlacedScreen(order: order)),
      );
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
      if (mounted) context.read<CartProvider>().load().catchError((_) {});
    } finally {
      if (mounted) setState(() => _placing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cartProvider = context.watch<CartProvider>();
    final cart = cartProvider.cart;

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: _loadingSetup
          ? const LoadingView()
          : _setupError != null
              ? ErrorView(message: _setupError!, onRetry: _setup)
              : ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
                  StepCard(
                    step: 1,
                    title: 'Pick up your order',
                    child: _pickupInfo(cart.store?.name, cart.store?.location),
                  ),
                  const SizedBox(height: 12),
                  StepCard(
                    step: 2,
                    title: 'Confirm order',
                    child: Column(children: [
                      for (final i in cart.items)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(6)),
                              child: Text('${i.quantity}×', style: const TextStyle(fontWeight: FontWeight.w800)),
                            ),
                            const SizedBox(width: 10),
                            Expanded(child: Text(i.name)),
                            Text(money(i.lineTotal), style: const TextStyle(fontWeight: FontWeight.w700)),
                          ]),
                        ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _note,
                        maxLength: 300,
                        decoration: const InputDecoration(hintText: 'Note for the store (e.g. less spicy)', prefixIcon: Icon(Icons.edit_note_rounded), counterText: ''),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  StepCard(
                    step: 3,
                    title: 'Payment method',
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      _payOption('cash', Icons.payments_outlined, 'Cash on pickup', 'Pay at the store when you collect your food', true),
                      _payOption('khqr', Icons.qr_code_2_rounded, 'KHQR', 'Scan with ABA, ACLEDA, Wing or any KHQR bank app',
                          _settings?.khqrAvailable == true),
                      _payOption('card', Icons.credit_card_rounded, 'Credit / debit card', 'Visa, Mastercard, UnionPay, JCB',
                          _settings?.cardAvailable == true),
                      if (_settings?.paymentTestMode == true && _pay != 'cash')
                        const Padding(
                          padding: EdgeInsets.only(top: 4),
                          child: Text('TEST MODE: KHQR and card are simulated, no money moves.',
                              style: TextStyle(color: Color(0xFF8A6500), fontWeight: FontWeight.w700, fontSize: 12.5)),
                        ),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(children: [
                        _row('Total', money(cart.total), total: true),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 20),
                  GradientButton(
                    label: _pay == 'cash' ? 'Place order' : 'Place order & pay',
                    trailing: money(cart.total),
                    loading: _placing || cartProvider.loading,
                    onPressed: cart.isEmpty ? null : _placeOrder,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _pay == 'cash'
                        ? 'You pay in cash when you pick up your food.'
                        : 'Your order goes to the store as soon as the payment is confirmed.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5),
                  ),
                ]),
    );
  }

  Widget _pickupInfo(String? store, String? location) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          const Icon(Icons.storefront_rounded, color: AppColors.primary, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Pick up at ${store ?? 'the store'}', style: const TextStyle(fontWeight: FontWeight.w800)),
              if (location != null && location.isNotEmpty) Text(location, style: const TextStyle(color: AppColors.textMuted)),
              const SizedBox(height: 4),
              const Text("We'll notify you when it's ready. Show your pickup code at the counter.", style: TextStyle(fontSize: 12.5)),
            ]),
          ),
        ]),
      );

  Widget _payOption(String value, IconData icon, String title, String subtitle, bool available) {
    final selected = _pay == value;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected ? AppColors.primaryLight : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: selected ? AppColors.primary : AppColors.border, width: selected ? 1.6 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: available ? () => setState(() => _pay = value) : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(children: [
              Icon(icon, color: available ? AppColors.primary : AppColors.textMuted),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(available ? title : '$title · not available', style: TextStyle(fontWeight: FontWeight.w800, color: available ? AppColors.text : AppColors.textMuted)),
                  Text(subtitle, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                ]),
              ),
              Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                  color: selected ? AppColors.primary : AppColors.textMuted),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _row(String label, String value, {bool total = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(label, style: TextStyle(fontWeight: total ? FontWeight.w800 : FontWeight.w500, fontSize: total ? 17 : 14))),
          Text(value, style: TextStyle(fontWeight: total ? FontWeight.w900 : FontWeight.w600, fontSize: total ? 18 : 14, color: total ? AppColors.accent : AppColors.text)),
        ]),
      );
}
