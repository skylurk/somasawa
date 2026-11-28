import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:somasawa/data/doc_store.dart';
import 'package:somasawa/data/local_repositories.dart';

/// Test-only accounts. Nothing here is a real credential.
const testPassword = 'test-pass-123';

const testSeed = {
  'schools': [
    {'id': 's_b', 'name': 'Okore'},
    {'id': 's_a', 'name': 'Kodiaga'},
    {'id': 's_c', 'name': 'Closed', 'active': false},
  ],
  'students': [
    {'id': 'st1', 'schoolId': 's_a', 'firstName': 'Jane', 'lastName': 'Doe'},
    {'id': 'st2', 'schoolId': 's_a', 'firstName': 'John', 'lastName': 'Smith'},
    {
      'id': 'st3',
      'schoolId': 's_b',
      'firstName': 'Other',
      'lastName': 'School',
    },
  ],
  'educators': [
    {
      'id': 'e1',
      'username': 't.teacher',
      'firstName': 'Tessa',
      'lastName': 'T',
      'role': 'teacher',
      'schoolIds': ['s_a'],
      'password': testPassword,
    },
    {
      'id': 'e2',
      'username': 't.lead',
      'firstName': 'Leo',
      'lastName': 'L',
      'role': 'leadTeacher',
      'schoolIds': ['s_a'],
      'password': testPassword,
    },
    {
      'id': 'e3',
      'username': 't.mentor',
      'firstName': 'Mina',
      'lastName': 'M',
      'role': 'mentor',
      'schoolIds': ['s_a', 's_b'],
      'password': testPassword,
    },
    {
      'id': 'e4',
      'username': 't.coord',
      'firstName': 'Cora',
      'lastName': 'C',
      'role': 'programCoordinator',
      'schoolIds': [],
      'password': testPassword,
    },
    {
      'id': 'e5',
      'username': 't.gone',
      'firstName': 'Gone',
      'lastName': 'G',
      'role': 'teacher',
      'schoolIds': ['s_a'],
      'active': false,
      'password': testPassword,
    },
    {
      'id': 'e6',
      'username': 't.new',
      'firstName': 'Nia',
      'lastName': 'N',
      'role': 'teacher',
      'schoolIds': ['s_a'],
      'mustChangePassword': true,
      'password': testPassword,
    },
  ],
};

class StringBundle extends CachingAssetBundle {
  StringBundle(this.files);
  final Map<String, String> files;

  @override
  Future<ByteData> load(String key) async {
    final s = files[key];
    if (s == null) throw StateError('missing test asset $key');
    return ByteData.sublistView(Uint8List.fromList(utf8.encode(s)));
  }
}

Future<LocalDevBackend> testBackend([
  Map<String, Object> prefs = const {},
]) async {
  SharedPreferences.setMockInitialValues(prefs);
  return LocalDevBackend(
    prefs: await SharedPreferences.getInstance(),
    bundle: StringBundle({'seed.json': jsonEncode(testSeed)}),
    assetPath: 'seed.json',
  );
}

/// A store on the same mocked preferences, seeded with the test students.
/// Call after [testBackend], which resets the mocked preferences.
Future<LocalDocStore> testStore(LocalDevBackend backend) async {
  final store = LocalDocStore(await SharedPreferences.getInstance());
  await backend.seedStudentsInto(store);
  return store;
}

/// Loads the real fonts so widget tests lay text out as a phone does.
/// Without this, tests use a placeholder font that is much wider and
/// reports overflows that do not happen on a device.
/// Call through `tester.runAsync(loadAppFonts)`.
Future<void> loadAppFonts() async {
  final root = Platform.environment['FLUTTER_ROOT']!;
  final roboto = FontLoader('Roboto');
  for (final w in ['Regular', 'Medium', 'Bold']) {
    roboto.addFont(
      File('$root/bin/cache/artifacts/material_fonts/Roboto-$w.ttf')
          .readAsBytes()
          .then((b) => ByteData.sublistView(b)),
    );
  }
  await roboto.load();
  final cfg = File('.dart_tool/package_config.json').readAsStringSync();
  final m = RegExp(
    r'"name":\s*"material_symbols_icons",\s*"rootUri":\s*"([^"]+)"',
  ).firstMatch(cfg)!;
  final dir = Uri.parse(m.group(1)!).toFilePath();
  final icons =
      FontLoader('packages/material_symbols_icons/MaterialSymbolsRounded')
        ..addFont(
          File('$dir/lib/fonts/MaterialSymbolsRounded.ttf')
              .readAsBytes()
              .then((b) => ByteData.sublistView(b)),
        );
  await icons.load();
}
