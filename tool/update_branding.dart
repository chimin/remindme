import 'dart:convert';
import 'dart:io';

import 'package:image/image.dart' as image;

const _defaultIconSource =
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png';
const _defaultFeatureSource = 'store/google/feature-graphic.png';
const _iconCatalogPath =
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Contents.json';

class _Export {
  const _Export(this.path, this.width, this.height);

  final String path;
  final int width;
  final int height;
}

class _Options {
  const _Options({
    required this.iconSource,
    required this.featureSource,
    required this.outputDir,
  });

  final File iconSource;
  final File featureSource;
  final Directory outputDir;
}

void main(List<String> args) {
  final workspace = Directory.fromUri(
    File.fromUri(Platform.script).parent.parent.uri,
  );
  final options = _parseArgs(args, workspace);
  if (options == null) return;

  try {
    _generate(workspace, options);
  } on FormatException catch (error) {
    stderr.writeln(error.message);
    exitCode = 1;
  } on FileSystemException catch (error) {
    stderr.writeln(error.message);
    exitCode = 1;
  }
}

_Options? _parseArgs(List<String> args, Directory workspace) {
  String? iconSource;
  String? featureSource;
  String? outputDir;

  for (var i = 0; i < args.length; i++) {
    final arg = args[i];
    if (arg == '-h' || arg == '--help') {
      _printUsage(stdout);
      return null;
    }

    String? valueFor(String flag) {
      if (arg == flag) {
        if (i + 1 >= args.length) {
          throw FormatException('Missing value for $flag.');
        }
        return args[++i];
      }
      if (arg.startsWith('$flag=')) {
        return arg.substring(flag.length + 1);
      }
      return null;
    }

    try {
      final iconValue = valueFor('--icon-source');
      if (iconValue != null) {
        iconSource = iconValue;
        continue;
      }
      final featureValue = valueFor('--feature-source');
      if (featureValue != null) {
        featureSource = featureValue;
        continue;
      }
      final outputValue = valueFor('--output-dir');
      if (outputValue != null) {
        outputDir = outputValue;
        continue;
      }
    } on FormatException catch (error) {
      stderr.writeln(error.message);
      _printUsage(stderr);
      exitCode = 64;
      return null;
    }

    stderr.writeln('Unknown argument: $arg');
    _printUsage(stderr);
    exitCode = 64;
    return null;
  }

  return _Options(
    iconSource: iconSource != null
        ? File(iconSource)
        : File.fromUri(workspace.uri.resolve(_defaultIconSource)),
    featureSource: featureSource != null
        ? File(featureSource)
        : File.fromUri(workspace.uri.resolve(_defaultFeatureSource)),
    outputDir: outputDir != null ? Directory(outputDir) : workspace,
  );
}

void _printUsage(IOSink sink) {
  sink.writeln('''
Usage: dart run tool/update_branding.dart [options]

Options:
  --icon-source <path>     Square source image for app and Play Store icons
                           (default: $_defaultIconSource)
  --feature-source <path>  Source image for the Play Store feature graphic
                           (default: $_defaultFeatureSource)
  --output-dir <path>      Destination root directory
                           (default: repository root)
  -h, --help               Show this help message
''');
}

void _generate(Directory workspace, _Options options) {
  final icon = _readImage(options.iconSource);
  final feature = _readImage(options.featureSource);
  if (icon.width != icon.height) {
    throw const FormatException('The icon source must be square.');
  }

  final catalogFile = File.fromUri(workspace.uri.resolve(_iconCatalogPath));
  final exports = _iconExports(catalogFile);
  final outputRoot = options.outputDir.uri;

  for (final export in exports) {
    _exportImage(icon, options.iconSource, outputRoot, export);
  }
  _exportImage(
    feature,
    options.featureSource,
    outputRoot,
    const _Export('store/google/feature-graphic.png', 1024, 500),
  );

  stdout.writeln(
    'Generated ${exports.length + 1} branding assets in ${options.outputDir.path}',
  );
}

image.Image _readImage(File file) {
  if (!file.existsSync()) {
    throw FileSystemException('Image not found: ${file.path}');
  }
  final decoded = image.decodeImage(file.readAsBytesSync());
  if (decoded == null) {
    throw FormatException('Cannot decode image: ${file.path}');
  }
  return decoded;
}

List<_Export> _iconExports(File catalogFile) {
  const androidSizes = {
    'mdpi': 48,
    'hdpi': 72,
    'xhdpi': 96,
    'xxhdpi': 144,
    'xxxhdpi': 192,
  };
  final exports = <_Export>[
    const _Export('store/google/app-icon.png', 512, 512),
    for (final entry in androidSizes.entries)
      _Export(
        'android/app/src/main/res/mipmap-${entry.key}/ic_launcher.png',
        entry.value,
        entry.value,
      ),
  ];

  final catalog = jsonDecode(catalogFile.readAsStringSync());
  if (catalog is! Map<String, Object?> || catalog['images'] is! List<Object?>) {
    throw const FormatException(
      'The iOS icon catalog must contain an images array.',
    );
  }

  final seenPaths = <String>{for (final export in exports) export.path};
  for (final entry in catalog['images'] as List<Object?>) {
    if (entry is! Map<String, Object?>) {
      throw const FormatException('Invalid iOS icon entry.');
    }
    final filename = entry['filename'];
    if (filename is! String ||
        filename.contains('/') ||
        filename.contains('\\') ||
        !filename.endsWith('.png') ||
        filename == '.png') {
      throw FormatException('Invalid iOS icon filename: $filename');
    }

    final sizeParts = (entry['size'] as String?)?.split('x');
    final scaleText = entry['scale'] as String?;
    final scale = scaleText != null && scaleText.endsWith('x')
        ? double.tryParse(scaleText.substring(0, scaleText.length - 1))
        : null;
    final rawWidth = sizeParts != null && sizeParts.length == 2
        ? double.tryParse(sizeParts[0])
        : null;
    final rawHeight = sizeParts != null && sizeParts.length == 2
        ? double.tryParse(sizeParts[1])
        : null;
    if (rawWidth == null || rawHeight == null || scale == null) {
      throw FormatException('Invalid size or scale for $filename');
    }

    final width = rawWidth * scale;
    final height = rawHeight * scale;
    if (width <= 0 ||
        height <= 0 ||
        width != width.truncateToDouble() ||
        height != height.truncateToDouble()) {
      throw FormatException('Invalid pixel dimensions for $filename');
    }

    final path = 'ios/Runner/Assets.xcassets/AppIcon.appiconset/$filename';
    if (seenPaths.add(path)) {
      exports.add(_Export(path, width.toInt(), height.toInt()));
    }
  }

  return exports;
}

void _exportImage(
  image.Image source,
  File sourceFile,
  Uri outputRoot,
  _Export export,
) {
  final destination = File.fromUri(outputRoot.resolve(export.path));
  // Keep full-resolution sources intact when regenerating in place.
  if (_sameExistingFile(destination, sourceFile) &&
      source.width == export.width &&
      source.height == export.height &&
      !source.hasAlpha) {
    return;
  }

  final normalized = source.convert(format: image.Format.uint8, numChannels: 4);
  final resized = image.copyResize(
    normalized,
    width: export.width,
    height: export.height,
    interpolation: image.Interpolation.cubic,
  );
  final canvas = image.Image(
    width: export.width,
    height: export.height,
    numChannels: 3,
  );
  image.fill(canvas, color: image.ColorRgb8(255, 255, 255));
  final opaque = image.compositeImage(canvas, resized);

  destination.parent.createSync(recursive: true);
  destination.writeAsBytesSync(image.encodePng(opaque, singleFrame: true));
}

bool _sameExistingFile(File a, File b) {
  if (!a.existsSync() || !b.existsSync()) return false;
  final pathA = a.resolveSymbolicLinksSync();
  final pathB = b.resolveSymbolicLinksSync();
  return Platform.isWindows
      ? pathA.toLowerCase() == pathB.toLowerCase()
      : pathA == pathB;
}
