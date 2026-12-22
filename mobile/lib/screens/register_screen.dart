import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
    HapticFeedback.mediumImpact();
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
    IconData? prefixIcon,
    Widget? suffixIcon,
    String? Function(String?)? validator,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: _c[k],
          keyboardType: type,
          obscureText: obscure,
          decoration: InputDecoration(
            labelText: label,
            prefixIcon: prefixIcon != null ? Icon(prefixIcon, size: 20) : null,
            suffixIcon: suffixIcon,
          ),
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
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.all(20),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: AppColors.border),
                  boxShadow: AppColors.cardShadow,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: _field('firstName', 'Prénom')),
                        const SizedBox(width: 10),
                        Expanded(child: _field('lastName', 'Nom')),
                      ],
                    ),
                    _field(
                      'email',
                      'Adresse e-mail (Gmail, universitaire…)',
                      type: TextInputType.emailAddress,
                      prefixIcon: Icons.mail_outline_rounded,
                      validator: (v) {
                        final s = (v ?? '').trim();
                        return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$').hasMatch(s)
                            ? null
                            : 'Adresse e-mail invalide';
                      },
                    ),
                    _field(
                      'phone',
                      'Téléphone (+216 ...)',
                      type: TextInputType.phone,
                      prefixIcon: Icons.phone_outlined,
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
                      prefixIcon: Icons.lock_outline_rounded,
                      suffixIcon: IconButton(
                        icon: Icon(_hidePwd ? Icons.visibility_off_outlined : Icons.visibility_outlined),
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
                    const SizedBox(height: 16),
                    const Text('Je veux surtout…', style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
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
                            onSelected: (_) {
                              HapticFeedback.selectionClick();
                              setState(() => _role = r.key);
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Material(
                      type: MaterialType.transparency,
                      child: CheckboxListTile(
                        value: _accepted,
                        onChanged: (v) => setState(() => _accepted = v ?? false),
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        title: const Text(
                          "J'accepte les conditions et la charte de confiance Thniyti.",
                          style: TextStyle(fontSize: 12.5),
                        ),
                      ),
                    ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text(
                          _error!,
                          style: const TextStyle(color: AppColors.red, fontWeight: FontWeight.w600),
                        ),
                      ),
                    const SizedBox(height: 6),
                    ElevatedButton(
                      onPressed: _loading ? null : _submit,
                      child: _loading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Text('Créer mon compte'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}
