import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/theme.dart';
import 'results_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _from = TextEditingController(text: 'Ennasr'), _to = TextEditingController(text: "SUP'COM");
  DateTime _date = DateTime.now().add(const Duration(days: 1));
  int _seats = 1;

  void _swap() => setState(() { final t = _from.text; _from.text = _to.text; _to.text = t; });

  Future<void> _pickDate() async {
    final d = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 90)));
    if (d != null) setState(() => _date = d);
  }

  void _search() => Navigator.push(context, MaterialPageRoute(
      builder: (_) => ResultsScreen(from: _from.text, to: _to.text, date: _date, seats: _seats)));

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
      Text('Bonjour 👋', style: Theme.of(context).textTheme.bodyMedium),
      Text('Où vas-tu ?', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold, color: AppColors.petrol)),
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: AppColors.petrol, borderRadius: BorderRadius.circular(20)),
        child: Column(children: [
          _box(TextField(controller: _from, decoration: const InputDecoration(labelText: 'Départ', prefixIcon: Icon(Icons.radio_button_unchecked, size: 16)))),
          const SizedBox(height: 8),
          Stack(alignment: Alignment.centerRight, children: [
            _box(TextField(controller: _to, decoration: const InputDecoration(labelText: 'Arrivée', prefixIcon: Icon(Icons.location_on, color: AppColors.orange)))),
            IconButton.filledTonal(onPressed: _swap, icon: const Icon(Icons.swap_vert)),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: OutlinedButton.icon(style: OutlinedButton.styleFrom(backgroundColor: Colors.white, minimumSize: const Size.fromHeight(48)),
                onPressed: _pickDate, icon: const Icon(Icons.calendar_today, size: 16), label: Text(DateFormat('EEE d MMM', 'fr').format(_date)))),
            const SizedBox(width: 8),
            DropdownButton<int>(value: _seats, dropdownColor: Colors.white, underline: const SizedBox(),
                items: [for (var i = 1; i <= 4; i++) DropdownMenuItem(value: i, child: Text('  $i  ', style: const TextStyle(color: Colors.white)))],
                onChanged: (v) => setState(() => _seats = v!), iconEnabledColor: Colors.white),
          ]),
          const SizedBox(height: 12),
          ElevatedButton.icon(onPressed: _search, icon: const Icon(Icons.search), label: const Text('Rechercher')),
        ]),
      ),
      const SizedBox(height: 24),
      Text('Trajets fréquents', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
      Wrap(spacing: 8, children: [for (final r in ['La Marsa', 'Tunis centre'])
        ActionChip(avatar: const Icon(Icons.history, size: 16), label: Text("$r → SUP'COM"),
            onPressed: () => setState(() { _from.text = r; _to.text = "SUP'COM"; }))]),
    ])),
  );

  Widget _box(Widget child) => ClipRRect(borderRadius: BorderRadius.circular(12), child: Container(color: Colors.white, child: child));
}
