import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smart_chat_ai/models/contact_model.dart';
import 'package:smart_chat_ai/providers/contact_provider.dart';
import 'package:smart_chat_ai/screens/analysis_screen.dart';
import 'package:smart_chat_ai/services/openrouter_service.dart';
import 'package:smart_chat_ai/widgets/moonchul_dialog.dart';
import 'package:smart_chat_ai/widgets/target_selector.dart';

class _Contacts extends ContactProvider {
  final ContactModel target;
  _Contacts(this.target);
  @override
  List<ContactModel> get contacts => [target];
  @override
  ContactModel? get activeTarget => target;
}

void main() {
  final contact =
      ContactModel(id: 'known', name: 'Alex', relationship: 'Friend');

  for (final referee in [false, true]) {
    testWidgets(
        '${referee ? 'Referee' : 'Replies'} retains an explicit Not set',
        (tester) async {
      final provider = _Contacts(contact);
      await tester.pumpWidget(ChangeNotifierProvider<ContactProvider>.value(
        value: provider,
        child: MaterialApp(
            home: referee
                ? Scaffold(
                    body: MoonchulDialog(
                        isPage: true,
                        contacts: [contact],
                        targetContact: contact,
                        openRouterService: OpenRouterService(apiKey: 'test')))
                : const AnalysisScreen()),
      ));
      expect(
          tester
              .widget<TargetSelector>(find.byType(TargetSelector))
              .selected
              ?.id,
          'known');
      await tester.tap(find.descendant(
          of: find.byType(TargetSelector),
          matching: find.byType(OutlinedButton)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Not set'));
      await tester.pumpAndSettle();
      expect(
          tester.widget<TargetSelector>(find.byType(TargetSelector)).selected,
          isNull);
      // A cancelled selection must keep the explicit empty choice.
      await tester.tap(find.descendant(
          of: find.byType(TargetSelector),
          matching: find.byType(OutlinedButton)));
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.byType(SimpleDialog))).pop();
      await tester.pumpAndSettle();
      expect(
          tester.widget<TargetSelector>(find.byType(TargetSelector)).selected,
          isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      provider.dispose();
    });
  }

  testWidgets('overlay selector can clear a contact and works without contacts',
      (tester) async {
    ContactModel? selected = contact;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: StatefulBuilder(
      builder: (_, update) => TargetSelector(
          contacts: [contact],
          selected: selected,
          onChanged: (value) => update(() => selected = value)),
    ))));
    await tester.tap(find.byType(DropdownButton<Object>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Not set').last);
    await tester.pumpAndSettle();
    expect(selected, isNull);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: TargetSelector(
      contacts: const [],
      selected: null,
      onChanged: (_) {},
    ))));
    expect(find.text('Not set'), findsOneWidget);
    expect(
        tester
            .widget<DropdownButton<Object>>(find.byType(DropdownButton<Object>))
            .onChanged,
        isNotNull);
  });
}
