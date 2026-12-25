import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/network/api_client.dart';
import '../../../core/widgets/common.dart';
import '../providers/auth_provider.dart';
import '../screens/auth_screen.dart';

class RegisterForm extends StatefulWidget {
  const RegisterForm({super.key, required this.onLogin});
  final VoidCallback onLogin;

  @override
  State<RegisterForm> createState() => _RegisterFormState();
}

class _RegisterFormState extends State<RegisterForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _id = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  String _type = 'student';
  bool _loading = false;
  ApiException? _error;
  int _attempt = 0;

  @override
  void dispose() {
    for (final c in [_name, _email, _id, _phone, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await context.read<AuthProvider>().register({
        'name': _name.text.trim(),
        'email': _email.text.trim(),
        'phone': _phone.text.trim(),
        'password': _password.text,
        'password_confirmation': _confirm.text,
        'university_id': _id.text.trim(),
        'user_type': _type,
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _attempt++;
      });
      _form.currentState!.validate();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String? _server(String field) => _error?.fieldError(field);

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _form,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Create account', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            const Text('I am a', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'student', label: Text('Student'), icon: Icon(Icons.school_outlined)),
                ButtonSegment(value: 'lecturer', label: Text('Lecturer')),
                ButtonSegment(value: 'staff', label: Text('Staff')),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() => _type = s.first),
            ),
            const SizedBox(height: 18),
            _field(_name, 'Full name', Icons.person_outline, 'name', validator: (v) => v!.trim().length < 2 ? 'Enter your name' : null),
            _field(_email, 'University email', Icons.alternate_email, 'email',
                keyboard: TextInputType.emailAddress, validator: (v) => !RegExp(r'^\S+@\S+\.\S+$').hasMatch(v!.trim()) ? 'Enter a valid email' : null),
            _field(_id, _type == 'student' ? 'Student ID (e.g. e20230001)' : 'Staff ID',
                Icons.badge_outlined, 'university_id',
                validator: (v) => v!.trim().isEmpty ? 'Enter your ID' : null),
            _field(_phone, 'Phone number', Icons.phone_outlined, 'phone',
                keyboard: TextInputType.phone, validator: (v) => v!.replaceAll(' ', '').length < 8 ? 'Enter a valid phone number' : null),
            _field(_password, 'Password', Icons.lock_outline, 'password', obscure: true, help: 'At least 8 characters with letters and numbers',
                validator: (v) => v!.length < 8 || !RegExp(r'[A-Za-z]').hasMatch(v) || !RegExp(r'\d').hasMatch(v)
                    ? 'At least 8 characters with letters and numbers'
                    : null),
            _field(_confirm, 'Confirm password', Icons.lock_outline, 'password_confirmation', obscure: true,
                validator: (v) => v != _password.text ? 'Passwords do not match' : null),
            if (_error != null && _error!.errors == null)
              AuthAlert(_error!.message, attempt: _attempt),
            const SizedBox(height: 8),
            GradientButton(label: 'Create account', loading: _loading, onPressed: _submit),
            const SizedBox(height: 8),
            AuthSwitch(question: 'Already have an account?', action: 'Log in', onTap: widget.onLogin),
      ]),
    );
  }

  Widget _field(TextEditingController c, String hint, IconData icon, String key,
      {bool obscure = false, String? help, TextInputType? keyboard, String? Function(String?)? validator}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: c,
        obscureText: obscure,
        keyboardType: keyboard,
        textInputAction: TextInputAction.next,
        decoration: InputDecoration(hintText: hint, helperText: help, prefixIcon: Icon(icon)),
        validator: (v) => validator?.call(v) ?? _server(key),
        onChanged: (_) {
          if (_server(key) != null) setState(() => _error = null);
        },
      ),
    );
  }
}
