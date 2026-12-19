import 'package:material_ui/material_ui.dart';
import 'package:multi_contact_picker/multi_contact_picker.dart';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatefulWidget {
  const ExampleApp({super.key});

  @override
  State<ExampleApp> createState() => _ExampleAppState();
}

class _ExampleAppState extends State<ExampleApp> {
  ThemeMode _mode = ThemeMode.system;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Multi Contact Picker',
      debugShowCheckedModeBanner: false,
      themeMode: _mode,
      theme: ThemeData(colorSchemeSeed: Colors.indigo),
      darkTheme: ThemeData(
        colorSchemeSeed: Colors.indigo,
        brightness: Brightness.dark,
      ),
      // multi_contact_picker uses flutter/material.dart, so apps on
      // material_ui pass their theme and translations through this bridge.
      // ignore: deprecated_member_use
      builder: (context, child) => MaterialUiCompatibilityBridge(child: child!),
      home: HomeScreen(
        themeMode: _mode,
        onThemeMode: (m) => setState(() => _mode = m),
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.themeMode,
    required this.onThemeMode,
  });

  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeMode;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _fakeContacts = false;
  bool _phonePicker = false;
  PickerPresentation _presentation = PickerPresentation.page;
  PickerStyle _style = PickerStyle.adaptive;
  ContactSelectionMode _mode = ContactSelectionMode.contact;
  int? _max;
  bool _search = true;
  bool _index = true;
  bool _customTiles = false;
  bool _addContact = true;
  List<PickedContact> _picked = const [];

  Future<void> _open() async {
    final result = await MultiContactPicker.show(
      context,
      mode: _phonePicker
          ? ContactPickerMode.systemPreferred
          : ContactPickerMode.inApp,
      presentation: _presentation,
      style: _style,
      source: _fakeContacts
          ? FakeContactsSource(
              contacts: [
                ...FakeContactsSource.generate(250),
                ...FakeContactsSource.international(),
              ],
            )
          : null,
      selectionMode: _mode,
      maxSelection: _max,
      initiallySelected: _picked.map((p) => p.id),
      showSearch: _search,
      showAlphabetIndex: _index,
      tileBuilder: _customTiles ? _tile : null,
      showAddContact: _addContact,
    );
    if (result != null) setState(() => _picked = result);
  }

  Widget _tile(
    BuildContext context,
    PickerContact contact,
    bool selected,
    VoidCallback toggle,
  ) {
    // The picker is built with flutter/material.dart, so a material_ui
    // ListTile needs its own Material to draw on.
    return Material(
      type: MaterialType.transparency,
      child: ListTile(
        onTap: toggle,
        title: Text(contact.displayName),
        subtitle: Text(
          contact.phones.length == 1
              ? '1 number'
              : '${contact.phones.length} numbers',
        ),
        trailing: Icon(selected ? Icons.favorite : Icons.favorite_border),
      ),
    );
  }

  /// A label with a control under it, so long labels never squeeze it.
  Widget _option(String label, Widget control) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        SizedBox(width: double.infinity, child: control),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Multi Contact Picker')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          SwitchListTile(
            title: const Text('Use sample contacts'),
            subtitle: const Text('250 made-up contacts, no permission needed'),
            value: _fakeContacts,
            onChanged: (v) => setState(() => _fakeContacts = v),
          ),
          SwitchListTile(
            title: const Text("Use the phone's own picker"),
            subtitle: const Text(
              'No contacts permission. Falls back to the list where the '
              'phone can only pick one contact.',
            ),
            value: _phonePicker,
            onChanged: (v) => setState(() => _phonePicker = v),
          ),
          _option(
            'Look',
            SegmentedButton<PickerStyle>(
              segments: const [
                ButtonSegment(
                  value: PickerStyle.adaptive,
                  label: Text('Adaptive'),
                ),
                ButtonSegment(
                  value: PickerStyle.material,
                  label: Text('Android'),
                ),
                ButtonSegment(value: PickerStyle.cupertino, label: Text('iOS')),
              ],
              selected: {_style},
              onSelectionChanged: (v) => setState(() => _style = v.single),
            ),
          ),
          _option(
            'Open as',
            SegmentedButton<PickerPresentation>(
              segments: const [
                ButtonSegment(
                  value: PickerPresentation.page,
                  label: Text('Page'),
                ),
                ButtonSegment(
                  value: PickerPresentation.dialog,
                  label: Text('Dialog'),
                ),
                ButtonSegment(
                  value: PickerPresentation.bottomSheet,
                  label: Text('Sheet'),
                ),
              ],
              selected: {_presentation},
              onSelectionChanged: (s) =>
                  setState(() => _presentation = s.first),
            ),
          ),
          _option(
            'Pick',
            SegmentedButton<ContactSelectionMode>(
              segments: const [
                ButtonSegment(
                  value: ContactSelectionMode.contact,
                  label: Text('Contacts'),
                ),
                ButtonSegment(
                  value: ContactSelectionMode.phone,
                  label: Text('Numbers'),
                ),
                ButtonSegment(
                  value: ContactSelectionMode.email,
                  label: Text('Emails'),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: (s) => setState(() => _mode = s.first),
            ),
          ),
          _option(
            'Limit',
            DropdownButton<int?>(
              value: _max,
              items: const [
                DropdownMenuItem(value: null, child: Text('No limit')),
                DropdownMenuItem(value: 1, child: Text('1 (single)')),
                DropdownMenuItem(value: 3, child: Text('3')),
                DropdownMenuItem(value: 10, child: Text('10')),
              ],
              onChanged: (v) => setState(() => _max = v),
            ),
          ),
          SwitchListTile(
            title: const Text('Search bar'),
            value: _search,
            onChanged: (v) => setState(() => _search = v),
          ),
          SwitchListTile(
            title: const Text('A–Z index'),
            value: _index,
            onChanged: (v) => setState(() => _index = v),
          ),
          SwitchListTile(
            title: const Text('New contact row'),
            subtitle: const Text("Opens the phone's new-contact screen"),
            value: _addContact,
            onChanged: (v) => setState(() => _addContact = v),
          ),
          SwitchListTile(
            title: const Text('Custom rows'),
            value: _customTiles,
            onChanged: (v) => setState(() => _customTiles = v),
          ),
          _option(
            'Theme',
            SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(value: ThemeMode.system, label: Text('Auto')),
                ButtonSegment(value: ThemeMode.light, label: Text('Light')),
                ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
              ],
              selected: {widget.themeMode},
              onSelectionChanged: (s) => widget.onThemeMode(s.first),
            ),
          ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(
              _picked.isEmpty
                  ? 'Nothing picked yet'
                  : 'Picked (${_picked.length})',
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          for (final p in _picked)
            ListTile(
              dense: true,
              title: Text(p.displayName),
              subtitle: Text(
                [
                  p.phone?.e164 ?? p.phone?.value,
                  p.email?.value,
                ].whereType<String>().join(' · '),
              ),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('open-picker'),
        onPressed: _open,
        icon: const Icon(Icons.contacts),
        label: const Text('Pick contacts'),
      ),
    );
  }
}
