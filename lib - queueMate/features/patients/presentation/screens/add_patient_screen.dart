// Add Patient form. Works offline: saves to SQLite and shows the token.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:queuemate/core/constants/app_colors.dart';
import 'package:queuemate/core/constants/app_constants.dart';
import 'package:queuemate/core/utils/date_utils.dart';
import 'package:queuemate/core/utils/snackbar.dart';
import 'package:queuemate/core/utils/validators.dart';
import 'package:queuemate/features/patients/presentation/providers/patient_provider.dart';
import 'package:queuemate/features/patients/presentation/widgets/token_dialog.dart';
import 'package:queuemate/features/queue/presentation/providers/queue_provider.dart';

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

    final provider = context.read<PatientProvider>();
    final queue = context.read<QueueProvider>();
    final entry = await provider.register(
      name: _name.text,
      age: int.parse(_age.text.trim()),
      gender: _gender!,
      contact: _contact.text,
      reason: _reason.text,
    );
    if (!mounted) return;
    if (entry == null) {
      AppSnack.error(context, provider.error ?? 'Could not register patient.');
      return;
    }

    await queue.load(); // make sure position / wait are up to date
    if (!mounted) return;
    await showTokenDialog(
      context,
      token: entry.tokenNumber,
      name: entry.patientName,
      position: queue.positionOf(entry),
      waitMinutes: queue.waitMinutesOf(entry),
    );
    if (!mounted) return;
    _formKey.currentState!.reset();
    _name.clear();
    _age.clear();
    _contact.clear();
    _reason.clear();
    setState(() => _gender = null);
  }

  @override
  Widget build(BuildContext context) {
    final saving = context.watch<PatientProvider>().isSaving;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Form(
            key: _formKey,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Register a walk-in patient',
                  style: TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textDark)),
              const SizedBox(height: 4),
              const Text('A unique token is generated automatically, even offline.',
                  style: TextStyle(color: AppColors.textGrey)),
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
                children: AppConstants.genders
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
                      style: TextStyle(color: AppColors.danger, fontSize: 12)),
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
                    color: AppColors.lightBlue, borderRadius: BorderRadius.circular(12)),
                child: Row(children: [
                  const Icon(Icons.schedule, size: 18, color: AppColors.primaryDark),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Registration time: ${AppDateUtils.dateTime(DateTime.now())} (recorded when you save)',
                      style: const TextStyle(fontSize: 13, color: AppColors.primaryDark),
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
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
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
