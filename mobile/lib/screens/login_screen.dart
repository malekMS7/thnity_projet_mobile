import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
    HapticFeedback.mediumImpact();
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
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 4,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Serveur Backend API',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.petrol),
              ),
              const SizedBox(height: 6),
              const Text(
                'Par défaut : Cloud HTTPS 24/7 (fonctionne en 4G / Wi-Fi partout)\nDéveloppement local : http://10.0.2.2:3000/api (émulateur)',
                style: TextStyle(fontSize: 12, color: AppColors.muted),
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
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ActionChip(
                    label: const Text('Cloud 24/7 (Vercel)', style: TextStyle(fontSize: 11.5)),
                    onPressed: () => setLocal(() => ctrl.text = Api.defaultBaseUrl),
                  ),
                  ActionChip(
                    label: const Text('Émulateur (10.0.2.2)', style: TextStyle(fontSize: 11.5)),
                    onPressed: () => setLocal(() => ctrl.text = 'http://10.0.2.2:3000/api'),
                  ),
                  ActionChip(
                    label: const Text('Localhost (PC)', style: TextStyle(fontSize: 11.5)),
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
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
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
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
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
    HapticFeedback.selectionClick();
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
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(24, 6, 24, 28),
            children: [
              FadeSlideIn(
                index: 0,
                child: Row(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: AppColors.cardShadow,
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Image.asset(
                          'assets/icon/app_icon.png',
                          width: 58,
                          height: 58,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Thniyti',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: AppColors.petrol,
                            letterSpacing: -0.5,
                          ),
                        ),
                        Text(
                          'Covoiturage universitaire',
                          style: TextStyle(fontSize: 12.5, color: AppColors.muted, fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              FadeSlideIn(
                index: 1,
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: AppColors.border),
                    boxShadow: AppColors.cardShadow,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Bon retour !',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Connecte-toi avec ton e-mail universitaire.',
                        style: TextStyle(fontSize: 13.5, color: AppColors.muted),
                      ),
                      const SizedBox(height: 20),
                      TextField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'E-mail universitaire (@supcom.tn)',
                          prefixIcon: Icon(Icons.mail_outline_rounded),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _pwd,
                        obscureText: _hide,
                        decoration: InputDecoration(
                          labelText: 'Mot de passe',
                          prefixIcon: const Icon(Icons.lock_outline_rounded),
                          suffixIcon: IconButton(
                            icon: Icon(_hide ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                            onPressed: () => setState(() => _hide = !_hide),
                          ),
                        ),
                      ),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.red.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.error_outline, size: 16, color: AppColors.red),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _error!,
                                    style: const TextStyle(color: AppColors.red, fontSize: 12.5, fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      const SizedBox(height: 20),
                      ElevatedButton(
                        onPressed: _loading ? null : _submit,
                        child: _loading
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Text('Se connecter'),
                      ),
                      const SizedBox(height: 10),
                      Center(
                        child: TextButton(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const RegisterScreen()),
                          ),
                          child: const Text("Pas encore de compte ? S'inscrire"),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),
              FadeSlideIn(
                index: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Accès rapide comptes démo SUP\'COM :',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.muted),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ActionChip(
                          avatar: const Icon(Icons.person_outline, size: 15, color: AppColors.petrol),
                          label: const Text('Yasmine (Passagère)', style: TextStyle(fontSize: 11.5)),
                          onPressed: () => _fillDemo('yasmine.yahia@supcom.tn', 'Secret123!'),
                        ),
                        ActionChip(
                          avatar: const Icon(Icons.directions_car_outlined, size: 15, color: AppColors.orange),
                          label: const Text('Karim (Conducteur)', style: TextStyle(fontSize: 11.5)),
                          onPressed: () => _fillDemo('karim.benali@supcom.tn', 'Secret123!'),
                        ),
                        ActionChip(
                          avatar: const Icon(Icons.admin_panel_settings_outlined, size: 15, color: AppColors.green),
                          label: const Text('Admin SUP\'COM', style: TextStyle(fontSize: 11.5)),
                          onPressed: () => _fillDemo('admin@supcom.tn', 'Admin123!'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}
