/// Spike builds only (`--dart-define=CHAT_SIDELOAD=true`, docs/chat-spike.md): the
/// Chat model files are copied from a folder the developer filled over USB instead of
/// being downloaded. No network; the sizes and SHA-256 sums are checked as usual.
library;

import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../runtime/network.dart';

/// True in a spike build.
const bool chatSideloadBuild = bool.fromEnvironment('CHAT_SIDELOAD');

/// `<app external files>/chat-models-v1`, created by the app so that it owns it.
/// Android only.
Future<Directory> sideloadFolder([
  Future<Directory?> Function() external = getExternalStorageDirectory,
]) async {
  final root = await external();
  return Directory('${root!.path}/chat-models-v1').create(recursive: true);
}

/// [ModelTransport] that reads the file named by the address's last part from
/// [folder].
class SideloadTransport implements ModelTransport {
  /// Creates the transport.
  const SideloadTransport(this.folder);

  /// Where the files were put.
  final Future<Directory> Function() folder;

  @override
  Future<ModelResponse> get(Uri url, {int offset = 0}) async {
    final file = File('${(await folder()).path}/${url.pathSegments.last}');
    if (!file.existsSync()) {
      throw HttpException('HTTP 404', uri: url);
    }
    final length = file.lengthSync();
    return ModelResponse(
      body: file.openRead(offset),
      resumed: offset > 0,
      contentLength: length - offset,
    );
  }
}
