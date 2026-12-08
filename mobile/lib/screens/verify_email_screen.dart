import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/theme.dart';
import 'shell.dart';

class VerifyEmailScreen extends StatefulWidget {
  final String? email;
  final bool goHomeOnSuccess;
  const VerifyEmailScreen({super.key, this.email, this.goHomeOnSuccess = false});

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  final _code = TextEditingController();
  bool _loading = false, _resending = false;
  String? _error, _info;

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
      await Api.post('/auth/resend-code');
      setState(() => _info = 'Nouveau code envoyé sur ton e-mail universitaire.');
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
                  ? 'Nous avons envoyé un code à 6 chiffres à ${widget.email}. En mode développement local, il s\'affiche aussi dans la console du backend.'
                  : 'Saisis le code à 6 chiffres envoyé sur ta boîte universitaire.',
            ),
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
