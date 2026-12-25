import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/app_provider.dart';
import '../services/firebase_service.dart';
import '../theme/app_theme.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _creating = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final app = context.read<AppProvider>();
    final email = _email.text.trim();
    try {
      _creating
          ? await app.register(email, _password.text, _name.text.trim())
          : await app.signIn(email, _password.text);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => _error = describeAuthError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: Form(
      key: _form,
      child: AutofillGroup(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Text(
              _creating ? 'Create an account' : 'Sign in',
              style: context.text.headlineLarge,
            ),
            const SizedBox(height: 4),
            Text(
              'You only need an account to publish alerts. New accounts have '
              'to be approved as an authority first.',
              style: context.text.bodyMedium,
            ),
            const SizedBox(height: 24),
            if (_creating) ...[
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Name'),
                autofillHints: const [AutofillHints.name],
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                validator: (v) => v!.trim().isEmpty ? 'Enter your name' : null,
              ),
              const SizedBox(height: 16),
            ],
            TextFormField(
              controller: _email,
              decoration: const InputDecoration(labelText: 'Email'),
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              textInputAction: TextInputAction.next,
              validator: (v) => RegExp(r'^\S+@\S+\.\S+$').hasMatch(v!.trim())
                  ? null
                  : 'Enter an email address',
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _password,
              decoration: const InputDecoration(labelText: 'Password'),
              obscureText: true,
              autofillHints: [
                _creating ? AutofillHints.newPassword : AutofillHints.password,
              ],
              onFieldSubmitted: (_) => _submit(),
              validator: (v) =>
                  v!.length < 6 ? 'Use at least 6 characters' : null,
            ),
            if (_error != null) ...[
              const SizedBox(height: 16),
              Text(
                _error!,
                style: context.text.titleSmall!.copyWith(
                  color: context.colors.critical,
                ),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(
                _busy
                    ? 'One moment'
                    : _creating
                    ? 'Create account'
                    : 'Sign in',
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => setState(() {
                      _creating = !_creating;
                      _error = null;
                    }),
              child: Text(
                _creating ? 'I already have an account' : 'Create an account',
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
