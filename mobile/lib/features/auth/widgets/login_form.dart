import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/network/api_client.dart';
import '../../../core/widgets/common.dart';
import '../providers/auth_provider.dart';
import '../screens/auth_screen.dart';

class LoginForm extends StatefulWidget {
  const LoginForm({super.key, required this.onRegister, required this.onForgot});
  final VoidCallback onRegister;
  final VoidCallback onForgot;

  @override
  State<LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<LoginForm> {
  final _form = GlobalKey<FormState>();
  final _login = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _loading = false;
  String? _error;
  int _attempt = 0;

  @override
  void dispose() {
    _login.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await context.read<AuthProvider>().login(_login.text, _password.text);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.fieldError('login') ?? e.message;
          _attempt++;
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sessionMessage = context.watch<AuthProvider>().sessionMessage;

    final message = _error ?? sessionMessage;

    return Form(
      key: _form,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Log in', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 16),
        if (message != null) AuthAlert(message, attempt: _attempt),
        TextFormField(
          controller: _login,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(hintText: 'University email or ID', prefixIcon: Icon(Icons.badge_outlined)),
          validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter your email or ID' : null,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _password,
          obscureText: _obscure,
          onFieldSubmitted: (_) => _submit(),
          decoration: InputDecoration(
            hintText: 'Password',
            prefixIcon: const Icon(Icons.lock_outline_rounded),
            suffixIcon: IconButton(
              tooltip: _obscure ? 'Show password' : 'Hide password',
              icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
              onPressed: () => setState(() => _obscure = !_obscure),
            ),
          ),
          validator: (v) => (v == null || v.isEmpty) ? 'Enter your password' : null,
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(onPressed: widget.onForgot, child: const Text('Forgot your password?')),
        ),
        const SizedBox(height: 4),
        GradientButton(label: 'Log in', loading: _loading, onPressed: _submit),
        const SizedBox(height: 8),
        AuthSwitch(question: "Don't have an account?", action: 'Sign up', onTap: widget.onRegister),
      ]),
    );
  }
}
