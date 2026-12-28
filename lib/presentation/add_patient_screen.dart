// =====================================================================
// PRESENTATION: Add Patient form + token dialog.
// Works offline: saves to SQLite and shows the generated token.
// =====================================================================
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:queuemate/domain/domain.dart';
import 'package:queuemate/presentation/app_state.dart';
import 'package:queuemate/presentation/common.dart';

class AddPatientScreen extends StatefulWidget {
  const AddPatientScreen({super.key});
  @override
  State<AddPatientScreen> createState() => _AddPatientScreenState();
}

class _AddPatientScreenState extends State<AddPatientScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _age = TextEditingController();
  final _contact = TextEditingController();
  final _reason = TextEditingController();
  String? _gender;
  bool _genderError = false;

  @override
  void dispose() {
    _name.dispose();
    _age.dispose();
    _contact.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final valid = _formKey.currentState!.validate();
    setState(() => _genderError = _gender == null);
    if (!valid || _gender == null) return;

    final app = context.read<AppState>();
    final entry = await app.register(
      name: _name.text,
      age: int.parse(_age.text.trim()),
      gender: _gender!,
      contact: _contact.text,
      reason: _reason.text,
    );
    if (!mounted) return;
    if (entry == null) {
      showSnack(context, app.registerError ?? 'Could not register patient.', error: true);
      return;
    }
    await _tokenDialog(entry, app.positionOf(entry), app.waitOf(entry));
    if (!mounted) return;
    _formKey.currentState!.reset();
    _name.clear();
    _age.clear();
    _contact.clear();
    _reason.clear();
    setState(() => _gender = null);
  }

  Future<void> _tokenDialog(QueueEntry e, int? position, int? wait) {
    return showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Row(children: [
          Icon(Icons.check_circle, color: C.success),
          SizedBox(width: 8),
          Text('Patient Registered'),
        ]),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 18),
            decoration: BoxDecoration(
                color: C.lightBlue, borderRadius: BorderRadius.circular(16)),
            child: Column(children: [
              const Text('TOKEN NUMBER',
                  style: TextStyle(letterSpacing: 1.2, color: C.textGrey, fontSize: 12)),
              Text(e.tokenNumber,
                  style: const TextStyle(
                      fontSize: 44, fontWeight: FontWeight.w800, color: C.primaryDark)),
              Text(e.patientName, style: const TextStyle(fontWeight: FontWeight.w600)),
            ]),
          ),
          const SizedBox(height: 14),
          if (position != null) Text('Queue position: #$position'),
          if (wait != null)
            Text('Estimated wait: ${Fmt.waitText(wait)}',
                style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          const Text(kEstimateNote,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: C.textGrey)),
        ]),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(100, 44)),
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final saving = context.watch<AppState>().saving;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Form(
            key: _formKey,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Register a walk-in patient',
                  style: TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w700, color: C.textDark)),
              const Text('A unique token is generated automatically, even offline.',
                  style: TextStyle(color: C.textGrey)),
              const SizedBox(height: 18),
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                    labelText: 'Patient name *', prefixIcon: Icon(Icons.person_outline)),
                validator: Validators.name,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _age,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                    labelText: 'Age *', prefixIcon: Icon(Icons.cake_outlined)),
                validator: Validators.age,
              ),
              const SizedBox(height: 14),
              const Text('Gender *', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: kGenders
                    .map((g) => ChoiceChip(
                          label: Text(g),
                          selected: _gender == g,
                          onSelected: (_) => setState(() {
                            _gender = g;
                            _genderError = false;
                          }),
                        ))
                    .toList(),
              ),
              if (_genderError)
                const Padding(
                  padding: EdgeInsets.only(top: 6, left: 4),
                  child: Text('Please select a gender',
                      style: TextStyle(color: C.danger, fontSize: 12)),
                ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _contact,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                    labelText: 'Contact number (optional)',
                    prefixIcon: Icon(Icons.phone_outlined)),
                validator: Validators.optionalPhone,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _reason,
                maxLines: 2,
                decoration: const InputDecoration(
                    labelText: 'Reason for visit (optional)',
                    prefixIcon: Icon(Icons.notes_outlined)),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: C.lightBlue, borderRadius: BorderRadius.circular(12)),
                child: Row(children: [
                  const Icon(Icons.schedule, size: 18, color: C.primaryDark),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Registration time: ${Fmt.dateTime(DateTime.now())} (recorded when you save)',
                      style: const TextStyle(fontSize: 13, color: C.primaryDark),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: saving ? null : _submit,
                icon: saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.confirmation_number_outlined),
                label: Text(saving ? 'Saving…' : 'Register & Generate Token'),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
