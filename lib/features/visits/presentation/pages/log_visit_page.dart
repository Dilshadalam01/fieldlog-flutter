import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/enums/visit_outcome.dart';
import '../outcome_label.dart';
import '../widgets/photo_picker_field.dart';
import '../cubits/log_visit/log_visit_cubit.dart';
import '../cubits/log_visit/log_visit_state.dart';

class LogVisitPage extends StatefulWidget {
  const LogVisitPage({super.key});
  @override
  State<LogVisitPage> createState() => _LogVisitPageState();
}

class _LogVisitPageState extends State<LogVisitPage> {
  final _scroll = ScrollController();
  final _shop = TextEditingController();
  final _note = TextEditingController();
  VisitOutcome? _outcome;

  @override
  void dispose() {
    _scroll.dispose();
    _shop.dispose();
    _note.dispose();
    super.dispose();
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    final cubit = context.read<LogVisitCubit>();
    cubit.submit(_shop.text, _outcome, _note.text);
    if (cubit.state.invalidName || cubit.state.missingOutcome) {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return BlocConsumer<LogVisitCubit, LogVisitState>(
      listener: (context, state) {
        if (state.status == Submission.success) Navigator.of(context).pop(true);
      },
      builder: (context, state) => PopScope(
        canPop: !state.busy,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Log visit'),
            automaticallyImplyLeading: !state.busy,
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              controller: _scroll,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Shop name', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _shop,
                    enabled: !state.busy,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.storefront_outlined),
                      hintText: 'Enter shop name',
                      errorText: state.invalidName ? 'Enter a shop name' : null,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text('Visit outcome', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  _options(state),
                  if (state.missingOutcome && _outcome == null)
                    Text(
                      'Select a visit outcome',
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  const SizedBox(height: 24),
                  Text('Note (optional)', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _note,
                    enabled: !state.busy,
                    minLines: 3,
                    maxLines: 4,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      hintText: 'Add a note about this visit',
                    ),
                  ),
                  const SizedBox(height: 24),
                  PhotoPickerField(state),
                  const SizedBox(height: 24),
                  if (state.status == Submission.failure)
                    Semantics(
                      liveRegion: true,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Text(
                          'Could not save locally. Check device storage and try again.',
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ),
                    ),
                  _saveButton(state),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _options(LogVisitState state) => RadioGroup<VisitOutcome>(
    groupValue: _outcome,
    onChanged: (value) {
      if (!state.busy) setState(() => _outcome = value);
    },
    child: Card(
      child: Column(
        children: [
          for (final option in VisitOutcome.values)
            RadioListTile<VisitOutcome>(
              value: option,
              enabled: !state.busy,
              title: Text(option.label),
              selected: _outcome == option,
            ),
        ],
      ),
    ),
  );
  Widget _saveButton(LogVisitState state) => FilledButton.icon(
    onPressed: state.busy ? null : _submit,
    style: FilledButton.styleFrom(
      minimumSize: const Size(64, 56),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    icon: state.status == Submission.saving
        ? SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              semanticsLabel: 'Saving visit',
            ),
          )
        : const Icon(Icons.check),
    label: const Text('Save visit'),
  );
}
