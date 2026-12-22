import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/theme.dart';
import 'verify_email_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _c = {
    for (final k in ['firstName', 'lastName', 'email', 'phone', 'password'])
      k: TextEditingController()
  };
  String _role = 'both';
  int _studyYear = 2;
  bool _accepted = false, _loading = false, _hidePwd = true;
  String? _error;

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (!_accepted) {
      setState(() => _error = 'Accepte la charte de la communauté');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final email = _c['email']!.text.trim().toLowerCase();
      final res = await Api.register({
        'firstName': _c['firstName']!.text.trim(),
        'lastName': _c['lastName']!.text.trim(),
        'email': email,
        'phone': _c['phone']!.text.trim(),
        'password': _c['password']!.text,
        'studyYear': _studyYear,
        'rolePref': _role,
        'institution': "SUP'COM",
      });
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => VerifyEmailScreen(
            email: email,
            goHomeOnSuccess: true,
            initialDemoCode: res['demoCode']?.toString(),
          ),
        ),
        (_) => false,
      );
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _field(
    String k,
    String label, {
    TextInputType? type,
    bool obscure = false,
    Widget? suffixIcon,
    String? Function(String?)? validator,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: _c[k],
          keyboardType: type,
          obscureText: obscure,
          decoration: InputDecoration(labelText: label, suffixIcon: suffixIcon),
          validator: validator ??
              (v) => (v == null || v.trim().isEmpty) ? 'Champ requis' : null,
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Créer un compte')),
        body: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Row(
                children: [
                  Expanded(child: _field('firstName', 'Prénom')),
                  const SizedBox(width: 12),
                  Expanded(child: _field('lastName', 'Nom')),
                ],
              ),
              _field(
                'email',
                'E-mail universitaire',
                type: TextInputType.emailAddress,
                validator: (v) => (v ?? '').trim().toLowerCase().endsWith('@supcom.tn')
                    ? null
                    : 'E-mail @supcom.tn requis',
              ),
              _field(
                'phone',
                'Téléphone (+216 ...)',
                type: TextInputType.phone,
                validator: (v) {
                  final s = (v ?? '').trim();
                  if (s.isEmpty) return 'Numéro requis';
                  return RegExp(r'^\+?[0-9 ]{8,15}$').hasMatch(s)
                      ? null
                      : 'Numéro invalide (8 à 15 chiffres)';
                },
              ),
              _field(
                'password',
                'Mot de passe (8+ car., lettre + chiffre)',
                obscure: _hidePwd,
                suffixIcon: IconButton(
                  icon: Icon(_hidePwd ? Icons.visibility_off : Icons.visibility),
                  onPressed: () => setState(() => _hidePwd = !_hidePwd),
                ),
                validator: (v) {
                  final s = v ?? '';
                  if (s.length < 8) return '8 caractères minimum';
                  if (!RegExp(r'[A-Za-z]').hasMatch(s) || !RegExp(r'\d').hasMatch(s)) {
                    return 'Inclure au moins une lettre et un chiffre';
                  }
                  return null;
                },
              ),
              DropdownButtonFormField<int>(
                initialValue: _studyYear,
                decoration: const InputDecoration(labelText: "Année d'études"),
                items: [
                  for (var y = 1; y <= 5; y++)
                    DropdownMenuItem(value: y, child: Text('${y}e année')),
                ],
                onChanged: (v) => setState(() => _studyYear = v ?? 2),
              ),
              const SizedBox(height: 14),
              const Text('Je veux surtout…', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  for (final r in {
                    'passenger': 'Voyager',
                    'driver': 'Conduire',
                    'both': 'Les deux'
                  }.entries)
                    ChoiceChip(
                      label: Text(r.value),
                      selected: _role == r.key,
                      onSelected: (_) => setState(() => _role = r.key),
                    ),
                ],
              ),
              CheckboxListTile(
                value: _accepted,
                onChanged: (v) => setState(() => _accepted = v ?? false),
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  "J'accepte les conditions et la charte de la communauté.",
                  style: TextStyle(fontSize: 12),
                ),
              ),
              if (_error != null)
                Text(_error!, style: const TextStyle(color: AppColors.red)),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: _loading ? null : _submit,
                child: _loading
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Continuer'),
              ),
            ],
          ),
        ),
      );
}
