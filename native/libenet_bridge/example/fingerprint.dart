import 'dart:io';
import 'package:libenet_bridge/libenet_bridge.dart';

Future<void> main() async {
  final lib = Platform.environment['LIBENET_LIB'] ??
      'rust/target/debug/liblibenet_bridge.dylib';
  await initLibeNet(libraryPath: lib);
  final m = authMode(5091188991553007784, 'd1e9c0de-0000-4000-8000-libenet0001');
  print(m.map((b) => b.toRadixString(16).padLeft(2, '0')).join());
}
