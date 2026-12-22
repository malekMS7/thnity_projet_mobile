import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/theme.dart';
import 'register_screen.dart';
import 'shell.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _pwd = TextEditingController();
  bool _hide = true, _loading = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _pwd.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await Api.login(_email.text.trim(), _pwd.text);
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const Shell()),
        );
      }
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'Connexion impossible au serveur API');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _configureServer() async {
    final current = await Api.getBaseUrl();
    if (!mounted) return;
    final ctrl = TextEditingController(text: current);
    String? statusMsg;
    bool? statusOk;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Serveur Backend API',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              const Text(
                'Par défaut : Cloud HTTPS 24/7 (fonctionne en 4G / Wi-Fi partout)\nDéveloppement local : http://10.0.2.2:3000/api (émulateur)',
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'URL de l\'API',
                  prefixIcon: Icon(Icons.dns_outlined),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ActionChip(
                    label: const Text('Cloud 24/7 (Vercel)', style: TextStyle(fontSize: 11)),
                    onPressed: () => setLocal(() => ctrl.text = Api.defaultBaseUrl),
                  ),
                  ActionChip(
                    label: const Text('Émulateur (10.0.2.2)', style: TextStyle(fontSize: 11)),
                    onPressed: () => setLocal(() => ctrl.text = 'http://10.0.2.2:3000/api'),
                  ),
                  ActionChip(
                    label: const Text('Localhost (PC)', style: TextStyle(fontSize: 11)),
                    onPressed: () => setLocal(() => ctrl.text = 'http://localhost:3000/api'),
                  ),
                ],
              ),
              if (statusMsg != null) ...[
                const SizedBox(height: 8),
                Text(
                  statusMsg!,
                  style: TextStyle(
                    color: statusOk == true ? AppColors.green : AppColors.red,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  OutlinedButton(
                    onPressed: () async {
                      final ok = await Api.checkHealth(ctrl.text);
                      setLocal(() {
                        statusOk = ok;
                        statusMsg = ok
                            ? 'Serveur Thniyti joignable (/health OK) ✔'
                            : 'Serveur injoignable à cette adresse.';
                      });
                    },
                    child: const Text('Tester'),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () async {
                        await Api.setBaseUrl(ctrl.text);
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      child: const Text('Enregistrer'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _fillDemo(String email, String pwd) {
    setState(() {
      _email.text = email;
      _pwd.text = pwd;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          actions: [
            IconButton(
              tooltip: 'Configurer l\'URL du serveur API',
              onPressed: _configureServer,
              icon: const Icon(Icons.dns_outlined, color: AppColors.petrol),
            ),
          ],
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.asset(
                      'assets/icon/app_icon.png',
                      width: 54,
                      height: 54,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Thniyti',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: AppColors.petrol,
                          letterSpacing: -0.4,
                        ),
                      ),
                      Text(
                        'Covoiturage étudiant',
                        style: TextStyle(fontSize: 12, color: Colors.black54),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'Bon retour !',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const Text('Connecte-toi avec ton e-mail universitaire.'),
              const SizedBox(height: 24),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'E-mail universitaire',
                  prefixIcon: Icon(Icons.mail_outline),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _pwd,
                obscureText: _hide,
                decoration: InputDecoration(
                  labelText: 'Mot de passe',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    icon: Icon(_hide ? Icons.visibility_off : Icons.visibility),
                    onPressed: () => setState(() => _hide = !_hide),
                  ),
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_error!, style: const TextStyle(color: AppColors.red)),
                ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _loading ? null : _submit,
                child: _loading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Se connecter'),
              ),
              const SizedBox(height: 12),
              Center(
                child: TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const RegisterScreen()),
                  ),
                  child: const Text("Pas encore de compte ? S'inscrire"),
                ),
              ),
              const Divider(height: 28),
              const Text(
                'Accès rapide comptes démo SUP\'COM :',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.black54),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ActionChip(
                    avatar: const Icon(Icons.person_outline, size: 15),
                    label: const Text('Yasmine (Passagère)', style: TextStyle(fontSize: 11)),
                    onPressed: () => _fillDemo('yasmine.yahia@supcom.tn', 'Secret123!'),
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.directions_car_outlined, size: 15),
                    label: const Text('Karim (Conducteur)', style: TextStyle(fontSize: 11)),
                    onPressed: () => _fillDemo('karim.benali@supcom.tn', 'Secret123!'),
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.admin_panel_settings_outlined, size: 15),
                    label: const Text('Admin SUP\'COM', style: TextStyle(fontSize: 11)),
                    onPressed: () => _fillDemo('admin@supcom.tn', 'Admin123!'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
}
