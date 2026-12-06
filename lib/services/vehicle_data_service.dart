import 'dart:async';

import '../models/vehicle_status.dart';
import 'ble_manager.dart';

import '../src/rust/api/crypto.dart' as rust_crypto;

typedef PacketDecryptor = String Function(String cipherHex);

class VehicleDataService {
  final BleManager _bleManager;
  final PacketDecryptor _decryptPacketHex;

  VehicleDataService({required BleManager bleManager})
    : _bleManager = bleManager,
      _decryptPacketHex = _decrypt;

  static String _decrypt(String cipherHex) {
    return rust_crypto.decryptPacketHex(cipherHex: cipherHex);
  }

  StreamSubscription<List<int>>? _dataSubscription;

  final StreamController<VehicleStatus> _statusController =
      StreamController<VehicleStatus>.broadcast();

  VehicleStatus _status = VehicleStatus.initial;

  Timer? _findCarTimer;

  VehicleStatus get status => _status;

  Stream<VehicleStatus> get statusStream => _statusController.stream;

  /// Start listening to BLE notification data.
  void start() {
    if (_dataSubscription != null) {
      return;
    }

    _dataSubscription = _bleManager.receivedDataStream.listen(
      _handleNotification,
    );
  }

  /// Handle one BLE notification.
  void _handleNotification(List<int> data) {
    try {
      // The official implementation converts every notification
      // into exactly 16 bytes before decrypting it.
      final cipherBytes = List<int>.generate(16, (index) {
        if (index >= data.length) {
          return 0;
        }

        return data[index] & 0xFF;
      });

      final cipherHex = cipherBytes
          .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
          .join()
          .toUpperCase();

      final plainHex = _decryptPacketHex(cipherHex).toUpperCase();

      if (plainHex.length < 8) {
        return;
      }

      final bytes = _hexToBytes(plainHex);

      if (bytes.length < 7) {
        return;
      }

      _parsePacket(plainHex, bytes);
    } catch (_) {
      // Ignore invalid or incomplete notification data.
    }
  }

  /// Convert HEX data into bytes.
  List<int> _hexToBytes(String hex) {
    final bytes = <int>[];

    for (var index = 0; index < 16; index++) {
      final start = index * 2;

      if (start + 2 > hex.length) {
        bytes.add(0);
        continue;
      }

      bytes.add(int.tryParse(hex.substring(start, start + 2), radix: 16) ?? 0);
    }

    return bytes;
  }

  /// Parse decrypted vehicle data.
  void _parsePacket(String plainHex, List<int> bytes) {
    switch (bytes[3]) {
      // Vehicle status.
      case 16:
        if (plainHex.length < 12) {
          return;
        }

        final voltageRaw = int.tryParse(plainHex.substring(8, 12), radix: 16);

        if (voltageRaw == null) {
          return;
        }

        final flags = bytes[6];

        _updateStatus(
          _status.copyWith(
            mileage: bytes[2],
            isUnlock: (flags & 0x80) == 0,
            isSetLock: (flags & 0x80) != 0,
            isPowerOn: (flags & 0x40) != 0,
            voltage: voltageRaw / 100,
          ),
        );
        break;

      // Arm response.
      case 129:
        _updateStatus(_status.copyWith(isSetLock: true, isUnlock: false));
        break;

      // Unlock response.
      case 130:
        _updateStatus(_status.copyWith(isUnlock: true, isSetLock: false));
        break;

      // Electric start response.
      case 132:
        _updateStatus(
          _status.copyWith(isPowerOn: true, isUnlock: true, isSetLock: false),
        );
        break;

      // Find vehicle response.
      case 133:
        _findCarTimer?.cancel();

        _updateStatus(_status.copyWith(isFindCar: true));

        _findCarTimer = Timer(const Duration(seconds: 2), () {
          if (!_statusController.isClosed) {
            _updateStatus(_status.copyWith(isFindCar: false));
          }
        });
        break;
    }
  }

  void _updateStatus(VehicleStatus status) {
    _status = status;

    if (!_statusController.isClosed) {
      _statusController.add(status);
    }
  }

  /// Release vehicle data resources.
  Future<void> dispose() async {
    _findCarTimer?.cancel();

    await _dataSubscription?.cancel();
    _dataSubscription = null;

    await _statusController.close();
  }
}
