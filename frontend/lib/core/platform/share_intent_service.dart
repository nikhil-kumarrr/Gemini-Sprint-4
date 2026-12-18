import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class SharedPayload {
  const SharedPayload({
    this.text,
    this.imageBytes,
    this.mimeType,
  });

  final String? text;
  final Uint8List? imageBytes;
  final String? mimeType;

  bool get hasImage => imageBytes != null && imageBytes!.isNotEmpty;
  bool get hasText => text != null && text!.trim().isNotEmpty;
}

/// Bridges native Android ACTION_SEND Share Intent (text & image) into Flutter.
class ShareIntentService {
  static const MethodChannel _channel = MethodChannel('com.nikhilkumar.fraudshieldai/share');
  final StreamController<SharedPayload> _controller = StreamController<SharedPayload>.broadcast();

  Stream<SharedPayload> get stream => _controller.stream;

  void initialize() {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onSharedPayload') {
        final payload = _parseMap(call.arguments);
        if (payload != null) {
          _controller.add(payload);
        }
      }
    });
  }

  Future<SharedPayload?> consumeInitialSharedPayload() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return null;
    }
    try {
      final result = await _channel.invokeMethod<dynamic>('getInitialSharedPayload');
      return _parseMap(result);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  SharedPayload? _parseMap(dynamic raw) {
    if (raw is! Map) return null;
    final map = Map<String, dynamic>.from(raw);
    final text = map['text']?.toString();
    final bytes = map['imageBytes'] is Uint8List ? map['imageBytes'] as Uint8List : null;
    final mime = map['mimeType']?.toString();
    if ((text == null || text.trim().isEmpty) && (bytes == null || bytes.isEmpty)) {
      return null;
    }
    return SharedPayload(text: text, imageBytes: bytes, mimeType: mime);
  }

  void dispose() {
    _controller.close();
  }
}
