/// A customisable picker for selecting several contacts at once, with search,
/// an A-Z index and built-in permission handling, or the phone's own picker
/// with no permission at all.
library;

export 'src/controller.dart'
    show MultiContactPickerController, PickerLoadState, ToggleResult;
export 'src/models.dart';
export 'src/phone_format.dart' show callingCodeFor, toE164;
export 'src/picker.dart';
export 'src/source.dart';
export 'src/strings.dart';
export 'src/theme.dart';
