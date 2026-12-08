import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/theme.dart';

class ReviewScreen extends StatefulWidget {
  final String bookingId;
  final String targetName;
  const ReviewScreen({super.key, required this.bookingId, required this.targetName});

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  static const _tagLabels = {
    'ponctuel': 'Ponctuel',
    'sympa': 'Sympa',
    'conduite_sure': 'Conduite sûre',
    'voiture_propre': 'Voiture propre',
    'respectueux': 'Respectueux',
    'en_retard': 'En retard',
    'conduite_dangereuse': 'Conduite brusque',
    'absent': 'Absent',
  };

  int _rating = 5;
  final Set<String> _tags = {};
  final _comment = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _sending = true);
    try {
      await Api.post('/reviews', {
        'bookingId': widget.bookingId,
        'rating': _rating,
        'tags': _tags.toList(),
        if (_comment.text.trim().isNotEmpty) 'comment': _comment.text.trim(),
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Merci pour ton évaluation ✔')),
      );
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('Évaluer ${widget.targetName}')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Comment s\'est passé le trajet ?',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var s = 1; s <= 5; s++)
                  IconButton(
                    iconSize: 40,
                    onPressed: () => setState(() => _rating = s),
                    icon: Icon(
                      s <= _rating ? Icons.star : Icons.star_border,
                      color: AppColors.orange,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            const Text('Points marquants (5 max.)', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final e in _tagLabels.entries)
                  FilterChip(
                    label: Text(e.value),
                    selected: _tags.contains(e.key),
                    onSelected: (sel) => setState(() {
                      if (sel && _tags.length < 5) {
                        _tags.add(e.key);
                      } else {
                        _tags.remove(e.key);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _comment,
              maxLines: 3,
              maxLength: 500,
              decoration: const InputDecoration(
                labelText: 'Commentaire (facultatif)',
                hintText: 'Trajet agréable, à l\'heure…',
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _sending ? null : _submit,
              child: _sending
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Envoyer mon avis'),
            ),
          ],
        ),
      );
}
