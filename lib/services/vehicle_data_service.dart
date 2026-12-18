
import 'dart:async';

import '../models/vehicle_status.dart';
import '../models/vehicle_settings.dart';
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

  final StreamController<VehicleSettings> _settingsController =
      StreamController<VehicleSettings>.broadcast();

  VehicleStatus _status = VehicleStatus.initial;
  VehicleSettings? _settings;

  Timer? _findCarTimer;

  VehicleStatus get status => _status;

  VehicleSettings? get settings => _settings;

  Stream<VehicleStatus> get statusStream => _statusController.stream;

  Stream<VehicleSettings> get settingsStream => _settingsController.stream;

  /// Start listening to BLE notification data.
  void start() {
    if (_dataSubscription != null) {
      return;
    }

    _dataSubscription = _bleManager.receivedDataStream.listen(
      _handleNotification,
    );
  }

  /// Request vehicle settings from the device.
  Future<void> requestVehicleSettings() async {
    if (!_bleManager.isCommunicationReady) {
      throw StateError('BLE communication is not ready.');
    }

    const commandHex = 'AB03B30600123456789017060E0E3A1C';

    final encryptedHex = rust_crypto.encryptCommandHex(
      commandHex: commandHex,
    );

    final commandBytes = <int>[];

    for (var index = 0; index + 1 < encryptedHex.length; index += 2) {
      final byte = int.tryParse(
        encryptedHex.substring(index, index + 2),
        radix: 16,
      );

      if (byte == null) {
        throw FormatException('Invalid encrypted command.');
      }

      commandBytes.add(byte);
    }

    if (encryptedHex.length.isOdd || commandBytes.length != 16) {
      throw FormatException('Invalid encrypted command length.');
    }

    await _bleManager.writeData(commandBytes);
  }

  /// Handle one BLE notification.
  void _handleNotification(List<int> data) {
    try {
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

      bytes.add(
        int.tryParse(hex.substring(start, start + 2), radix: 16) ?? 0,
      );
    }

    return bytes;
  }

  /// Parse decrypted vehicle data.
  void _parsePacket(String plainHex, List<int> bytes) {
    switch (bytes[3]) {
      case 16:
        if (plainHex.length < 12) {
          return;
        }

        final voltageRaw = int.tryParse(
          plainHex.substring(8, 12),
          radix: 16,
        );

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

      case 129:
        _updateStatus(
          _status.copyWith(isSetLock: true, isUnlock: false),
        );
        break;

      case 130:
        _updateStatus(
          _status.copyWith(isUnlock: true, isSetLock: false),
        );
        break;

      case 132:
        _updateStatus(
          _status.copyWith(
            isPowerOn: true,
            isUnlock: true,
            isSetLock: false,
          ),
        );
        break;

      case 133:
        _findCarTimer?.cancel();

        _updateStatus(_status.copyWith(isFindCar: true));

        _findCarTimer = Timer(const Duration(seconds: 2), () {
          if (!_statusController.isClosed) {
            _updateStatus(_status.copyWith(isFindCar: false));
          }
        });
        break;

      case 134:
        if (bytes.length < 12) {
          return;
        }

        final settings = VehicleSettings(
          levelIndex: bytes[4],
          bleFeelOnOff: bytes[5] == 1,
          nearUnlockIndex: bytes[6] - 1,
          feelVolume: bytes[7] == 1,
          acidBattery: (bytes[8] & 0x80) == 0,
          voltageId: bytes[8] & 0x7F,
          autoLock: bytes[10] == 1,
          feelRangeIndex: bytes[11] - 1,
        );

        _updateSettings(settings);
        break;
    }
  }

  void _updateStatus(VehicleStatus status) {
    _status = status;

    if (!_statusController.isClosed) {
      _statusController.add(status);
    }
  }

  void _updateSettings(VehicleSettings settings) {
    _settings = settings;

    if (!_settingsController.isClosed) {
      _settingsController.add(settings);
    }
  }

  /// Release vehicle data resources.
  Future<void> dispose() async {
    _findCarTimer?.cancel();

    await _dataSubscription?.cancel();
    _dataSubscription = null;

    await _statusController.close();
    await _settingsController.close();
  }
}
