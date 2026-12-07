import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/theme.dart';
import 'shell.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _c = {for (final k in ['firstName', 'lastName', 'email', 'phone', 'password']) k: TextEditingController()};
  String _role = 'both'; bool _accepted = false, _loading = false; String? _error;

  Future<void> _submit() async {
    if (!_form.currentState!.validate() || !_accepted) { setState(() => _error = 'Accepte la charte de la communauté'); return; }
    setState(() { _loading = true; _error = null; });
    try {
      await Api.register({..._c.map((k, v) => MapEntry(k, v.text.trim())), 'rolePref': _role, 'institution': "SUP'COM"});
      if (mounted) Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const Shell()), (_) => false);
    } on ApiException catch (e) { setState(() => _error = e.message); }
    finally { if (mounted) setState(() => _loading = false); }
  }

  Widget _field(String k, String label, {TextInputType? type, bool obscure = false, String? Function(String?)? validator}) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(controller: _c[k], keyboardType: type, obscureText: obscure,
        decoration: InputDecoration(labelText: label), validator: validator ?? (v) => (v == null || v.isEmpty) ? 'Champ requis' : null));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Créer un compte')),
    body: Form(key: _form, child: ListView(padding: const EdgeInsets.all(20), children: [
      Row(children: [Expanded(child: _field('firstName', 'Prénom')), const SizedBox(width: 12), Expanded(child: _field('lastName', 'Nom'))]),
      _field('email', 'E-mail universitaire', type: TextInputType.emailAddress,
          validator: (v) => (v ?? '').toLowerCase().endsWith('@supcom.tn') ? null : 'E-mail @supcom.tn requis'),
      _field('phone', 'Téléphone', type: TextInputType.phone),
      _field('password', 'Mot de passe (8 caractères min.)', obscure: true, validator: (v) => (v ?? '').length >= 8 ? null : '8 caractères minimum'),
      const Text('Je veux surtout…', style: TextStyle(fontWeight: FontWeight.w600)),
      Wrap(spacing: 8, children: [for (final r in {'passenger': 'Voyager', 'driver': 'Conduire', 'both': 'Les deux'}.entries)
        ChoiceChip(label: Text(r.value), selected: _role == r.key, onSelected: (_) => setState(() => _role = r.key))]),
      CheckboxListTile(value: _accepted, onChanged: (v) => setState(() => _accepted = v!), contentPadding: EdgeInsets.zero,
          title: const Text('J\'accepte les conditions et la charte de la communauté.', style: TextStyle(fontSize: 12))),
      if (_error != null) Text(_error!, style: const TextStyle(color: AppColors.red)),
      const SizedBox(height: 12),
      ElevatedButton(onPressed: _loading ? null : _submit, child: const Text('Continuer')),
    ])),
  );
}
