import 'dart:ffi' as ffi;
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

import '../../constants/windows_core_constants.dart';

// Windows amd64, Leadaxe/sing-box-lx v1.14.10-lx.57. Keep in sync with
// fetch_singbox_desktop.ps1 (called by fetch_singbox_windows.ps1) and service/core_security_windows.go.
const _coreSha256 =
    'c5c9edb8db0e08ca250c938ef0026e7d57397ba49927957617b1e21f0f174fdc';
const _cronetSha256 =
    '605af9efeb8daeab3926f6c3f34e0f075edf31645e2952be2e2a5dca13a97fc2';
const _coreName = WindowsCoreConstants.coreExecutableName;
const _cronetName = 'libcronet.dll';
const _maxLaunchPath = 260; // CreateProcessW module name limit.
// Reject oversized files before hashing (the pinned release is 71 and 10 MiB).
const _maxCoreBytes = 128 * 1024 * 1024;
const _maxCronetBytes = 32 * 1024 * 1024;

final _dosPath = RegExp(r'^[a-zA-Z]:\\');
final _volumeRoot = RegExp(
  r'^\\\\\?\\Volume\{[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\}\\$',
  caseSensitive: false,
);
final _invalidName = RegExp(r'[\x00-\x1f<>:"/\\|?*]|[. ]$');

/// Проверяет файлы ядра и удерживает дескрипторы Windows до выхода процесса.
final class WindowsCoreLease {
  WindowsCoreLease._(this.executable, this._handles);

  /// Канонический DOS-путь к проверенному EXE с префиксом `\\?\`.
  /// Передавайте напрямую в [Process.start] с `runInShell: false`.
  /// Блокировка файлов не закрепляет системное сопоставление букв дисков.
  final String executable;
  final List<int> _handles;

  /// Сверяет SHA-256 ядра и соседней `libcronet.dll` с пинами сборки.
  /// При ошибке освобождает все открытые дескрипторы и отклоняет запуск.
  /// Принимает абсолютный путь с буквой диска. UNC, пути устройств и точки
  /// повторной обработки (например, ссылки и junction) отклоняются.
  static Future<WindowsCoreLease> acquire(String executable) =>
      _acquire(executable, _coreSha256, _cronetSha256);

  /// Проверяет обычные тестовые файлы с контрольными SHA-256 теста.
  @visibleForTesting
  static Future<WindowsCoreLease> acquireForTesting(
    String executable, {
    required String executableSha256,
    required String cronetSha256,
  }) =>
      _acquire(executable, executableSha256, cronetSha256);

  static Future<WindowsCoreLease> _acquire(
    String executable,
    String coreSha256,
    String cronetSha256,
  ) async {
    if (!Platform.isWindows) {
      throw UnsupportedError('Windows core leases require Windows');
    }
    return Isolate.run(
      () => _acquireSync(executable, coreSha256, cronetSha256),
    );
  }

  static WindowsCoreLease _acquireSync(
    String executable,
    String coreSha256,
    String cronetSha256,
  ) {
    final path = executable.replaceAll('/', r'\');
    if (!_dosPath.hasMatch(path)) {
      throw const FileSystemException('Expected an absolute drive path');
    }
    final components = path.substring(3).split(r'\');
    if (components.last.toLowerCase() != _coreName ||
        components.any((name) => name.isEmpty || _invalidName.hasMatch(name))) {
      throw const FileSystemException('Invalid Windows core path');
    }

    final handles = <int>[];
    try {
      final rootPath = '\\\\?\\${path.substring(0, 3)}';
      final root = _open(rootPath, handles, directory: true);
      final volumeRoot = _win.finalPath(root);
      if (!_volumeRoot.hasMatch(volumeRoot) || !_win.isFixedDrive(volumeRoot)) {
        throw const FileSystemException('Expected a local fixed volume root');
      }
      var parent = volumeRoot;
      // Open one component at a time. OPEN_REPARSE_POINT applies only to
      // the last component of each open, so keep the checked ancestors open.
      for (final component in components.take(components.length - 1)) {
        final directory = _open('$parent$component', handles, directory: true);
        parent = '${_checkedChildPath(directory, parent)}\\';
      }
      final core = _open('$parent${components.last}', handles);
      final cronet = _open('$parent$_cronetName', handles);
      final canonicalCore = _checkedChildPath(core, parent, name: _coreName);
      _checkedChildPath(cronet, parent, name: _cronetName);
      // CreateProcessW accepts an extended DOS path, but rejects a GUID path.
      final launchPath = _win.finalPath(core, useVolumeGuid: false);
      if (launchPath.length >= _maxLaunchPath) {
        throw const FileSystemException('Canonical Windows path is too long');
      }
      final relativeCore = canonicalCore.substring(volumeRoot.length);
      if (!launchPath.toLowerCase().startsWith(rootPath.toLowerCase()) ||
          launchPath.substring(rootPath.length) != relativeCore) {
        throw const FileSystemException('Unexpected Windows drive mapping');
      }
      if (_win.sizeOf(core) > _maxCoreBytes ||
          _win.sizeOf(cronet) > _maxCronetBytes) {
        throw const FileSystemException('Windows core files exceed size limit');
      }
      _verifyHash(core, coreSha256, _coreName);
      _verifyHash(cronet, cronetSha256, _cronetName);
      return WindowsCoreLease._(launchPath, handles);
    } on Object {
      _closeHandles(handles);
      rethrow;
    }
  }

  static int _open(String path, List<int> handles, {bool directory = false}) {
    final handle = _win.open(path, directory: directory);
    handles.add(handle);
    _win.checkAttributes(handle, directory: directory);
    return handle;
  }

  static String _checkedChildPath(int handle, String parent, {String? name}) {
    final path = _win.finalPath(handle);
    if (!path.startsWith(parent)) {
      throw const FileSystemException('Unexpected canonical Windows parent');
    }
    final child = path.substring(parent.length);
    if (child.isEmpty ||
        _invalidName.hasMatch(child) ||
        (name != null && child.toLowerCase() != name)) {
      throw const FileSystemException('Unexpected canonical Windows name');
    }
    return path;
  }

  static void _verifyHash(int handle, String expected, String name) {
    final output = _DigestSink();
    final input = sha256.startChunkedConversion(output);
    _win.readChunks(handle, (chunk) => input.add(chunk));
    input.close();
    if (output.digest.toString() != expected) {
      throw FileSystemException('Unexpected SHA-256 for $name');
    }
  }

  /// Освобождает удерживаемые дескрипторы. Повторный вызов безопасен.
  void close() => _closeHandles(_handles);

  static void _closeHandles(List<int> handles) {
    for (final handle in handles.reversed) {
      _win.closeHandle(handle);
    }
    handles.clear();
  }
}

final class _DigestSink implements Sink<Digest> {
  late Digest digest;

  @override
  void add(Digest data) => digest = data;

  @override
  void close() {}
}

// FileAttributeTagInfo returns FILE_ATTRIBUTE_TAG_INFO (two DWORDs).
final class _FileAttributeTagInfo extends ffi.Struct {
  @ffi.Uint32()
  external int attributes;

  @ffi.Uint32()
  external int reparseTag;
}

final _win = _WindowsFileApi();

final class _WindowsFileApi {
  final _kernel = ffi.DynamicLibrary.open('kernel32.dll');

  late final _createFile = _kernel.lookupFunction<
      ffi.IntPtr Function(
        ffi.Pointer<Utf16>,
        ffi.Uint32,
        ffi.Uint32,
        ffi.Pointer<ffi.Void>,
        ffi.Uint32,
        ffi.Uint32,
        ffi.IntPtr,
      ),
      int Function(
        ffi.Pointer<Utf16>,
        int,
        int,
        ffi.Pointer<ffi.Void>,
        int,
        int,
        int,
      )>('CreateFileW');
  late final closeHandle =
      _kernel.lookupFunction<ffi.Int32 Function(ffi.IntPtr), int Function(int)>(
    'CloseHandle',
  );
  late final _getLastError =
      _kernel.lookupFunction<ffi.Uint32 Function(), int Function()>(
    'GetLastError',
    isLeaf: true,
  );
  late final _getInfo = _kernel.lookupFunction<
      ffi.Int32 Function(
        ffi.IntPtr,
        ffi.Int32,
        ffi.Pointer<_FileAttributeTagInfo>,
        ffi.Uint32,
      ),
      int Function(
        int,
        int,
        ffi.Pointer<_FileAttributeTagInfo>,
        int,
      )>('GetFileInformationByHandleEx');
  late final _finalPathName = _kernel.lookupFunction<
      ffi.Uint32 Function(
        ffi.IntPtr,
        ffi.Pointer<Utf16>,
        ffi.Uint32,
        ffi.Uint32,
      ),
      int Function(
        int,
        ffi.Pointer<Utf16>,
        int,
        int,
      )>('GetFinalPathNameByHandleW');
  late final _getDriveType = _kernel.lookupFunction<
      ffi.Uint32 Function(ffi.Pointer<Utf16>),
      int Function(ffi.Pointer<Utf16>)>('GetDriveTypeW');
  late final _getFileSize = _kernel.lookupFunction<
      ffi.Int32 Function(ffi.IntPtr, ffi.Pointer<ffi.Int64>),
      int Function(int, ffi.Pointer<ffi.Int64>)>('GetFileSizeEx');
  late final _readFile = _kernel.lookupFunction<
      ffi.Int32 Function(
        ffi.IntPtr,
        ffi.Pointer<ffi.Uint8>,
        ffi.Uint32,
        ffi.Pointer<ffi.Uint32>,
        ffi.Pointer<ffi.Void>,
      ),
      int Function(
        int,
        ffi.Pointer<ffi.Uint8>,
        int,
        ffi.Pointer<ffi.Uint32>,
        ffi.Pointer<ffi.Void>,
      )>('ReadFile');

  static const _invalidHandle = -1;
  static const _genericRead = 0x80000000;
  static const _listDirectory = 0x0001;
  static const _readAttributes = 0x0080;
  static const _shareRead = 0x0001;
  static const _openExisting = 3;
  static const _backupSemantics = 0x02000000;
  static const _openReparsePoint = 0x00200000;
  static const _attributeDirectory = 0x0010;
  static const _attributeReparsePoint = 0x0400;
  static const _fileAttributeTagInfo = 9;
  static const _volumeNameGuid = 1;
  static const _driveFixed = 3;
  static const _chunkSize = 64 * 1024;

  int open(String path, {required bool directory}) => using((arena) {
        final handle = _createFile(
          path.toNativeUtf16(allocator: arena),
          directory ? _listDirectory | _readAttributes : _genericRead,
          _shareRead,
          ffi.nullptr,
          _openExisting,
          _openReparsePoint | (directory ? _backupSemantics : 0),
          0,
        );
        if (handle == _invalidHandle) _fail('CreateFileW');
        return handle;
      });

  void checkAttributes(int handle, {required bool directory}) => using((arena) {
        final info = arena<_FileAttributeTagInfo>();
        if (_getInfo(
              handle,
              _fileAttributeTagInfo,
              info,
              ffi.sizeOf<_FileAttributeTagInfo>(),
            ) ==
            0) {
          _fail('GetFileInformationByHandleEx');
        }
        final attributes = info.ref.attributes;
        if (attributes & _attributeReparsePoint != 0 ||
            (attributes & _attributeDirectory != 0) != directory) {
          throw const FileSystemException('Unexpected Windows file attributes');
        }
      });

  String finalPath(int handle, {bool useVolumeGuid = true}) => using((arena) {
        final flags = useVolumeGuid ? _volumeNameGuid : 0;
        final capacity = _finalPathName(handle, ffi.nullptr, 0, flags);
        if (capacity == 0) _fail('GetFinalPathNameByHandleW');
        final buffer = arena<ffi.Uint16>(capacity).cast<Utf16>();
        final length = _finalPathName(handle, buffer, capacity, flags);
        if (length == 0) _fail('GetFinalPathNameByHandleW');
        if (length >= capacity) {
          throw const FileSystemException('Canonical Windows path changed');
        }
        return buffer.toDartString(length: length);
      });

  bool isFixedDrive(String root) => using((arena) {
        final path = root.toNativeUtf16(allocator: arena);
        return _getDriveType(path) == _driveFixed;
      });

  int sizeOf(int handle) => using((arena) {
        final bytes = arena<ffi.Int64>();
        if (_getFileSize(handle, bytes) == 0) _fail('GetFileSizeEx');
        return bytes.value;
      });

  void readChunks(int handle, void Function(List<int>) add) => using((arena) {
        final buffer = arena<ffi.Uint8>(_chunkSize);
        final read = arena<ffi.Uint32>();
        while (true) {
          if (_readFile(handle, buffer, _chunkSize, read, ffi.nullptr) == 0) {
            _fail('ReadFile');
          }
          if (read.value == 0) return;
          add(buffer.asTypedList(read.value));
        }
      });

  Never _fail(String operation) {
    final code = _getLastError();
    throw FileSystemException('$operation failed', null, OSError('', code));
  }
}
