import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/theme.dart';
import 'register_screen.dart';
import 'shell.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController(), _pwd = TextEditingController();
  bool _hide = true, _loading = false; String? _error;

  Future<void> _submit() async {
    setState(() { _loading = true; _error = null; });
    try {
      await Api.login(_email.text.trim(), _pwd.text);
      if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const Shell()));
    } on ApiException catch (e) { setState(() => _error = e.message); }
    catch (_) { setState(() => _error = 'Connexion impossible'); }
    finally { if (mounted) setState(() => _loading = false); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(24), children: [
      const SizedBox(height: 40),
      const Icon(Icons.alt_route, size: 44, color: AppColors.orange),
      const SizedBox(height: 16),
      Text('Bon retour !', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
      const Text('Connecte-toi avec ton e-mail universitaire.'),
      const SizedBox(height: 24),
      TextField(controller: _email, keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(labelText: 'E-mail universitaire', prefixIcon: Icon(Icons.mail_outline))),
      const SizedBox(height: 12),
      TextField(controller: _pwd, obscureText: _hide, decoration: InputDecoration(
          labelText: 'Mot de passe', prefixIcon: const Icon(Icons.lock_outline),
          suffixIcon: IconButton(icon: Icon(_hide ? Icons.visibility_off : Icons.visibility), onPressed: () => setState(() => _hide = !_hide)))),
      if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: const TextStyle(color: AppColors.red))),
      const SizedBox(height: 24),
      ElevatedButton(onPressed: _loading ? null : _submit, child: _loading ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Se connecter')),
      const SizedBox(height: 16),
      Center(child: TextButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RegisterScreen())),
          child: const Text('Pas encore de compte ? S\'inscrire'))),
    ])),
  );
}
