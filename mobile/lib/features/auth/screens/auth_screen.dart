import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/maps/campus_3d_map.dart';
import '../../../core/maps/campus_map_data.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/ticket.dart';
import '../widgets/forgot_password_form.dart';
import '../widgets/login_form.dart';
import '../widgets/register_form.dart';

enum AuthPage { login, register, forgotPassword }

/// Log in, sign up and reset password: a pickup ticket over the live campus map.
/// The map and ticket stay in place while the form on the ticket changes.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  AuthPage _page = AuthPage.login;
  CampusMap? _campus;

  @override
  void initState() {
    super.initState();
    // Without a connection the drawing simply has no pins; logging in reports the problem.
    context.read<CampusMapRepository>().load().then((c) {
      if (mounted) setState(() => _campus = c);
    }, onError: (_) {});
  }

  void _go(AuthPage page) {
    FocusScope.of(context).unfocus();
    setState(() => _page = page);
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    void toLogin() => _go(AuthPage.login);

    return PopScope(
      canPop: _page == AuthPage.login,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) toLogin();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: AppColors.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        child: Scaffold(
          resizeToAvoidBottomInset: false, // the keyboard moves the ticket, not the map
          body: Stack(children: [
            Positioned.fill(
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: Campus3DMap(campus: _campus, onStoreTap: (_) {}, startZoom: 1.35, courtOffset: const Offset(0, -0.32), intro: true, spotlight: true),
                ),
              ),
            ),
            Positioned.fill(
              child: Padding(
                padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
                child: SingleChildScrollView(
                  child: Stack(children: [
                    Positioned(top: media.viewPadding.top + 8, right: 12, child: ThemeToggle(background: AppColors.surface)),
                    Padding(
                      padding: EdgeInsets.fromLTRB(16, media.size.height * 0.27, 16, media.viewPadding.bottom + 16),
                      child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: Ticket(
                        photo: true,
                        shadow: true,
                        printing: true,
                        stub: _stub(),
                        slip: AnimatedSize(
                          duration: const Duration(milliseconds: 320),
                          curve: Curves.easeInOutCubic,
                          alignment: Alignment.topCenter,
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 260),
                            reverseDuration: Duration.zero,
                            child: Padding(
                              key: ValueKey(_page),
                              padding: const EdgeInsets.fromLTRB(22, 24, 22, 18),
                              child: switch (_page) {
                                AuthPage.login => LoginForm(onRegister: () => _go(AuthPage.register), onForgot: () => _go(AuthPage.forgotPassword)),
                                AuthPage.register => RegisterForm(onLogin: toLogin),
                                AuthPage.forgotPassword => ForgotPasswordForm(onLogin: toLogin),
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                    ),
                  ]),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _stub() {
    final campus = _campus;
    final open = campus?.stores.where((s) => s.isOpenNow).length ?? 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 16, 22, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const BrandLogo(size: 0.85, light: true),
        const SizedBox(height: 12),
        const Text('Order before class. Pick up with a code.', style: TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.w800, height: 1.15, letterSpacing: -0.3)),
        const SizedBox(height: 10),
        Row(children: [
          if (campus != null) ...[
            open > 0 ? LiveDot(color: AppColors.gold) : const Icon(Icons.circle, size: 9, color: Colors.white54),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Text(
              campus == null
                  ? 'Food and drinks from RUPP campus stores'
                  : '${campus.stores.length} campus stores, ${open > 0 ? '$open open now' : 'all closed right now'}',
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ]),
      ]),
    );
  }
}

/// A message on the ticket that shakes when it appears. Pass a new [attempt] to shake again.
class AuthAlert extends StatelessWidget {
  const AuthAlert(this.message, {super.key, this.attempt = 0});
  final String message;
  final int attempt;

  @override
  Widget build(BuildContext context) => Shake(
        key: ValueKey(attempt),
        child: Semantics(
          liveRegion: true,
          child: Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppColors.dangerSoft, borderRadius: BorderRadius.circular(12)),
            child: Text(message, style: TextStyle(color: AppColors.danger)),
          ),
        ),
      );
}

/// "Already have an account? Log in" at the bottom of a form.
class AuthSwitch extends StatelessWidget {
  const AuthSwitch({super.key, this.question, required this.action, required this.onTap});
  final String? question;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (question != null) Text(question!, style: TextStyle(color: AppColors.textMuted)),
          TextButton(onPressed: onTap, child: Text(action, style: const TextStyle(fontWeight: FontWeight.w800))),
        ],
      );
}
