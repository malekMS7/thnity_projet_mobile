import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/theme.dart';
import 'shell.dart';

class VerifyEmailScreen extends StatefulWidget {
  final String? email;
  final bool goHomeOnSuccess;
  final String? initialDemoCode;
  const VerifyEmailScreen({
    super.key,
    this.email,
    this.goHomeOnSuccess = false,
    this.initialDemoCode,
  });

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  final _code = TextEditingController();
  bool _loading = false, _resending = false;
  String? _error, _info, _demoCode;

  @override
  void initState() {
    super.initState();
    _demoCode = widget.initialDemoCode;
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final c = _code.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(c)) {
      setState(() => _error = 'Saisis le code à 6 chiffres reçu par e-mail');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _info = null;
    });
    try {
      await Api.post('/auth/verify', {'code': c});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('E-mail universitaire vérifié ✔')),
      );
      if (widget.goHomeOnSuccess) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const Shell()),
          (_) => false,
        );
      } else {
        Navigator.pop(context, true);
      }
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resend() async {
    setState(() {
      _resending = true;
      _error = null;
      _info = null;
    });
    try {
      final r = await Api.post('/auth/resend-code');
      final dc = r is Map ? r['demoCode']?.toString() : null;
      setState(() {
        if (dc != null) _demoCode = dc;
        _info = dc != null
            ? 'Nouveau code généré (mode démo sans serveur SMTP).'
            : 'Nouveau code envoyé sur ton e-mail universitaire.';
      });
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Vérifier mon e-mail')),
        body: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Icon(Icons.mark_email_read_outlined, size: 52, color: AppColors.petrol),
            const SizedBox(height: 16),
            Text(
              'Confirme ton adresse universitaire',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              widget.email != null
                  ? 'Un code de vérification à 6 chiffres a été généré pour ${widget.email}.'
                  : 'Saisis le code à 6 chiffres associé à ton adresse universitaire.',
            ),
            if (_demoCode != null) ...[
              const SizedBox(height: 14),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => setState(() => _code.text = _demoCode!),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.petrol.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.petrol.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.verified_user_outlined, color: AppColors.petrol),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Code démo (serveur sans SMTP) : $_demoCode\nAppuie ici pour remplir automatiquement',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.petrol,
                          ),
                        ),
                      ),
                      const Icon(Icons.touch_app_outlined, size: 18, color: AppColors.petrol),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
            TextField(
              controller: _code,
              keyboardType: TextInputType.number,
              maxLength: 6,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 24, letterSpacing: 8, fontWeight: FontWeight.bold),
              decoration: const InputDecoration(
                labelText: 'Code à 6 chiffres',
                counterText: '',
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_error!, style: const TextStyle(color: AppColors.red)),
              ),
            if (_info != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_info!, style: const TextStyle(color: AppColors.green)),
              ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _loading ? null : _verify,
              child: _loading
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Vérifier mon compte'),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: _resending ? null : _resend,
              child: const Text('Renvoyer un nouveau code'),
            ),
            if (widget.goHomeOnSuccess)
              TextButton(
                onPressed: () => Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (_) => const Shell()),
                  (_) => false,
                ),
                child: const Text('Plus tard (consulter les trajets)'),
              ),
          ],
        ),
      );
}
