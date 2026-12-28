// =====================================================================
// PRESENTATION: Login screen (staff accounts are created in Firebase).
// On success AppState.user changes and main.dart shows the home screen.
// =====================================================================
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:queuemate/domain/domain.dart';
import 'package:queuemate/presentation/app_state.dart';
import 'package:queuemate/presentation/common.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _hide = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    await context.read<AppState>().signIn(_email.text, _password.text);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration:
                        const BoxDecoration(color: C.lightBlue, shape: BoxShape.circle),
                    child: const Icon(Icons.local_hospital, size: 48, color: C.primary),
                  ),
                  const SizedBox(height: 16),
                  const Text('QueueMate',
                      style: TextStyle(
                          fontSize: 30, fontWeight: FontWeight.w800, color: C.primaryDark)),
                  const Text('Digital clinic queue management',
                      style: TextStyle(color: C.textGrey)),
                  const SizedBox(height: 32),
                  if (app.authError != null)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                          color: C.dangerBg, borderRadius: BorderRadius.circular(12)),
                      child: Text(app.authError!, style: const TextStyle(color: C.danger)),
                    ),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                        labelText: 'Email', prefixIcon: Icon(Icons.email_outlined)),
                    validator: Validators.email,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _password,
                    obscureText: _hide,
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        icon: Icon(_hide ? Icons.visibility_off : Icons.visibility),
                        onPressed: () => setState(() => _hide = !_hide),
                      ),
                    ),
                    validator: Validators.password,
                    onFieldSubmitted: (_) => _login(),
                  ),
                  const SizedBox(height: 22),
                  FilledButton(
                    onPressed: app.authLoading ? null : _login,
                    child: app.authLoading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                                strokeWidth: 2.4, color: Colors.white))
                        : const Text('Log In'),
                  ),
                  const SizedBox(height: 16),
                  const Text('Authorised clinic staff only.\nFirst login needs internet.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: C.textGrey)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
