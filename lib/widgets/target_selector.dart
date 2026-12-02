import 'package:flutter/material.dart';
import '../models/contact_model.dart';

enum _TargetOption { notSet }

/// Keeps an explicit cleared selection distinct from dismissing the selector.
class TargetSelector extends StatelessWidget {
  const TargetSelector(
      {super.key,
      required this.contacts,
      required this.selected,
      required this.onChanged,
      this.pageLayout = false});
  final bool pageLayout;
  final List<ContactModel> contacts;
  final ContactModel? selected;
  final ValueChanged<ContactModel?>? onChanged;

  @override
  Widget build(BuildContext context) {
    final choices = {for (final contact in contacts) contact.id: contact};
    final selection = choices[selected?.id];
    if (pageLayout) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Analysis target'),
          const SizedBox(height: 6),
          OutlinedButton(
            onPressed: onChanged == null
                ? null
                : () async {
                    final result = await showDialog<(ContactModel?,)>(
                      context: context,
                      builder: (dialogContext) => SimpleDialog(
                        title: const Text('Select a contact'),
                        children: [
                          SimpleDialogOption(
                            onPressed: () =>
                                Navigator.pop(dialogContext, (null,)),
                            child: const Text('Not set'),
                          ),
                          for (final contact in choices.values)
                            SimpleDialogOption(
                              onPressed: () =>
                                  Navigator.pop(dialogContext, (contact,)),
                              child: Text(
                                  '${contact.name} · ${contact.relationship}'),
                            ),
                        ],
                      ),
                    );
                    if (context.mounted && result != null) {
                      onChanged!(result.$1);
                    }
                  },
            child: Row(children: [
              Expanded(
                  child: Text(selection == null
                      ? 'Not set'
                      : '${selection.name} · ${selection.relationship}')),
              const Icon(Icons.arrow_drop_down),
            ]),
          ),
        ]),
      );
    }
    return InputDecorator(
      decoration: const InputDecoration(labelText: 'Analysis target'),
      child: DropdownButtonHideUnderline(
          child: DropdownButton<Object>(
        isExpanded: true,
        value: selection?.id ?? _TargetOption.notSet,
        items: [
          const DropdownMenuItem(
              value: _TargetOption.notSet, child: Text('Not set')),
          for (final entry in choices.entries)
            DropdownMenuItem(
                value: entry.key,
                child: Text('${entry.value.name} · ${entry.value.relationship}',
                    overflow: TextOverflow.ellipsis)),
        ],
        onChanged: onChanged == null
            ? null
            : (value) {
                onChanged!(
                    value == _TargetOption.notSet ? null : choices[value]);
              },
      )),
    );
  }
}
