import 'package:material_ui/material_ui.dart';
import 'package:forui/forui.dart';

/// Shared scaffold for create/edit forms: one scrollable column of fields and
/// a save button that shows progress while the request is in flight.
class FormPage extends StatelessWidget {
  final String title;
  final GlobalKey<FormState> formKey;
  final List<Widget> children;
  final bool busy;
  final VoidCallback onSave;
  final String saveLabel;

  const FormPage({
    super.key,
    required this.title,
    required this.formKey,
    required this.children,
    required this.busy,
    required this.onSave,
    this.saveLabel = 'Save',
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: Form(
          key: formKey,
          child: Column(children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                children: children,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: FButton(
                onPress: busy ? null : onSave,
                child: busy
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white))
                    : Text(saveLabel),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// A date input: type it (YYYY-MM-DD) or pick it.
class DateField extends StatelessWidget {
  final String label;
  final TextEditingController controller;

  const DateField({super.key, required this.label, required this.controller});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        keyboardType: TextInputType.datetime,
        decoration: InputDecoration(
          labelText: label,
          hintText: 'YYYY-MM-DD',
          suffixIcon: IconButton(
            icon: const Icon(Icons.event_outlined),
            onPressed: () async {
              final initial = DateTime.tryParse(controller.text) ?? DateTime.now();
              final picked = await showDatePicker(context: context, initialDate: initial, firstDate: DateTime(2000), lastDate: DateTime(2100));
              if (picked != null) controller.text = picked.toIso8601String().substring(0, 10);
            },
          ),
        ),
        validator: (v) => (v == null || v.trim().isEmpty || DateTime.tryParse(v.trim()) != null) ? null : 'Use YYYY-MM-DD',
      ),
    );
  }
}

/// A labelled text field with the shared spacing.
class LabeledField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final bool required;
  final bool email;
  final bool multiline;
  final String? hint;
  final TextInputType? keyboard;

  const LabeledField({super.key, required this.label, required this.controller, this.required = false, this.email = false, this.multiline = false, this.hint, this.keyboard});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        minLines: multiline ? 2 : 1,
        maxLines: multiline ? 5 : 1,
        keyboardType: keyboard ?? (email ? TextInputType.emailAddress : (multiline ? TextInputType.multiline : TextInputType.text)),
        decoration: InputDecoration(labelText: required ? '$label *' : label, hintText: hint),
        validator: (v) {
          final t = v?.trim() ?? '';
          if (required && t.isEmpty) return '$label is required';
          if (email && t.isNotEmpty && !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(t)) return 'Enter a valid email';
          return null;
        },
      ),
    );
  }
}

/// Trims a controller value, returning null for empty (so the API keeps its
/// own defaults instead of storing "").
String? fieldValue(TextEditingController c) {
  final v = c.text.trim();
  return v.isEmpty ? null : v;
}
