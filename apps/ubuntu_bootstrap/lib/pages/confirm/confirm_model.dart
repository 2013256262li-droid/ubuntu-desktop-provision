import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safe_change_notifier/safe_change_notifier.dart';
import 'package:subiquity_client/subiquity_client.dart';
import 'package:ubuntu_bootstrap/l10n.dart';
import 'package:ubuntu_bootstrap/pages/confirm/confirm_page.dart';
import 'package:ubuntu_bootstrap/pages/source/source_model.dart';
import 'package:ubuntu_bootstrap/pages/storage/storage_model.dart';
import 'package:ubuntu_bootstrap/pages/storage/storage_page.dart';
import 'package:ubuntu_bootstrap/services.dart';
import 'package:ubuntu_flavor/ubuntu_flavor.dart';
import 'package:ubuntu_provision/services.dart';

final confirmModelProvider = ChangeNotifierProvider(
  (_) => ConfirmModel(
    getService<InstallerService>(),
    getService<StorageService>(),
    getService<NetworkService>(),
    getService<ProductService>(),
    getService<SessionService>(),
  ),
);

/// View model for [ConfirmPage].
class ConfirmModel extends SafeChangeNotifier {
  /// Creates a model with the given installer and storage services.
  ConfirmModel(
    this._installer,
    this._storage,
    this._network,
    this._product,
    this._session,
  );

  final InstallerService _installer;
  final StorageService _storage;
  final NetworkService _network;
  final ProductService _product;
  final SessionService _session;
  List<Disk>? _disks;
  Map<String, List<Partition>>? _partitions;
  Map<String, List<Partition>>? _originals;

  /// The list of all disks
  List<Disk> get disks => _disks ?? [];

  /// The list of non-preserved disks, and preserved disks with any modified
  /// partitions.
  List<Disk> get modifiedDisks =>
      _disks
          ?.where(
            (d) =>
                d.preserve == false ||
                d.partitions.whereType<Partition>().any(
                      (p) =>
                          p.wipe != null ||
                          p.mount != null ||
                          (p.resize ?? false) ||
                          p.preserve == false,
                    ),
          )
          .toList() ??
      [];

  /// A map of changed partitions per each disk (sysname).
  Map<String, List<Partition>> get partitions => _partitions ?? {};

  var _hasBitLocker = false;

  /// Returns the original configuration of the specified partition.
  Partition? getOriginalPartition(String sysname, int number) {
    return _originals?[sysname]?.firstWhereOrNull((p) => p.number == number);
  }

  /// The selected guided storage target.
  GuidedStorageTarget? get guidedTarget => _storage.guidedTarget;

  /// The selected guided capability.
  GuidedCapability? get guidedCapability => _storage.guidedCapability;

  /// The version of the OS.
  ProductInfo get productInfo => _product.getProductInfo();

  /// A list of existing OS installations or null if not detected.
  List<OsProber>? get existingOS => _storage.existingOS;

  /// Whether BitLocker is detected.
  bool get hasBitLocker => _hasBitLocker;

  String? getEraseInstallOsName(GuidedStorageTargetEraseInstall target) {
    return disks
        .firstWhere((d) => d.id == target.diskId)
        .partitions
        .whereType<Partition>()
        .firstWhere((p) => p.number == target.partitionNumber)
        .os
        ?.long;
  }

  /// Initializes the model.
  Future<void> init() async {
    _hasBitLocker = await _storage.hasBitLocker();
    if (_storage.guidedTarget != null) {
      await _storage.setGuidedStorage();
    }
    await _storage.getStorage().then(_updateDisks);
    _originals = await _storage.getOriginalStorage().then(
          (disks) => Map.fromEntries(
            disks.map(
              (d) => MapEntry(
                d.sysname,
                d.partitions.whereType<Partition>().toList(),
              ),
            ),
          ),
        );
    notifyListeners();
  }

  /// Starts the installation process.
  Future<void> startInstallation() async {
    _storage.passphrase = null; // no longer needed
    await _installer.start();
  }

  Future<void> markNetworkConfigured() => _network.markConfigured();

  void _updateDisks(List<Disk> disks) {
    _disks = disks;
    _partitions = Map.fromEntries(
      disks.map((disk) {
        final partitions = disk.partitions.whereType<Partition>().toList();
        return MapEntry(disk.sysname, partitions);
      }).where((entry) => entry.value.isNotEmpty),
    );
    notifyListeners();
  }

  Future<void> reboot() => _session.reboot(immediate: true);

  String generateSummaryText({
    required UbuntuBootstrapLocalizations lang,
    required StorageType storageType,
    required String flavorName,
    required List<SourceSelection> sources,
    required String? sourceId,
    required bool installCodecs,
    required bool installDrivers,
  }) {
    final buffer = StringBuffer();

    buffer.writeln('=' * 60);
    buffer.writeln(lang.confirmPageTitle);
    buffer.writeln('=' * 60);
    buffer.writeln();

    buffer.writeln('[${lang.confirmSectionGeneralTitle}]');
    buffer.writeln('-' * 40);

    buffer.write('${lang.confirmEntryDiskSetup}: ');
    switch (storageType) {
      case StorageTypeAlongside():
        buffer.writeln(StoragePage.formatAlongside(
          lang,
          flavorName,
          existingOS ?? [],
        ));
      case StorageTypeErase():
        buffer.writeln(lang.installationTypeErase(flavorName));
      case StorageTypeManual():
        buffer.writeln(lang.installationTypeManual);
      case StorageTypeEraseInstall(target: final target):
        buffer.writeln(lang.installationTypeEraseAndInstall(
          getEraseInstallOsName(target) ?? 'unknown',
          flavorName,
        ));
      default:
        buffer.writeln('');
    }

    buffer.write('${lang.confirmEntryInstallationDisk}: ');
    for (final disk in modifiedDisks) {
      final fullName = <String?>[
        disk.model,
        disk.vendor,
      ].where((p) => p?.isNotEmpty ?? false).join(' ');
      buffer.writeln('$fullName ${disk.sysname}');
    }

    final source = sources.singleWhereOrNull(
      (source) => source.id == sourceId,
    );
    buffer.writeln('${lang.confirmEntryApplications}: ${source?.localizedTitle(lang) ?? ''}');
    buffer.writeln();

    buffer.writeln('[${lang.confirmSectionSecurityAndMoreTitle}]');
    buffer.writeln('-' * 40);

    final encryption = switch (guidedCapability) {
      GuidedCapability.LVM_LUKS => lang.confirmDiskEncryptionLVM,
      GuidedCapability.ZFS_LUKS_KEYSTORE => lang.confirmDiskEncryptionZFS,
      GuidedCapability.CORE_BOOT_ENCRYPTED => lang.confirmDiskEncryptionTPM,
      _ => lang.confirmDiskEncryptionNone,
    };
    buffer.writeln('${lang.confirmEntryDiskEncryption}: $encryption');

    final proprietary = switch ((
      codecs: installCodecs,
      drivers: installDrivers,
    )) {
      (codecs: true, drivers: true) =>
        lang.confirmProprietarySoftwareCodecsDrivers,
      (codecs: true, drivers: false) =>
        lang.confirmProprietarySoftwareCodecs,
      (codecs: false, drivers: true) =>
        lang.confirmProprietarySoftwareDrivers,
      _ => 'None',
    };
    buffer.writeln('${lang.confirmEntryProprietarySoftware}: $proprietary');
    buffer.writeln();

    buffer.writeln('[${lang.confirmPartitionsTitle}]');
    buffer.writeln('-' * 40);

    for (final entry in partitions.entries) {
      for (final partition in entry.value) {
        final original = getOriginalPartition(
          entry.key,
          partition.number ?? -1,
        );
        final mount = partition.mount ?? partition.effectiveMount;
        final format = partition.format ?? partition.effectiveFormat;
        final preserve = partition.preserve ?? false;
        final wipe = partition.wipe != null;

        buffer.write('- ${partition.sysname}: ');

        final String? name;
        if (!(partition.preserve ?? false) && mount == '/') {
          name = productInfo.toString();
        } else {
          name = partition.os?.long ?? partition.name ?? '';
        }
        if (name.isNotEmpty) {
          buffer.write('$name ');
        }

        if (guidedTarget is GuidedStorageTargetEraseInstall &&
            !preserve &&
            original != null) {
          buffer.write(lang.confirmTableErased);
        } else if (partition.resize ?? false) {
          buffer.write(lang.confirmTableResized(
            _formatByteSize(original?.size ?? 0),
            _formatByteSize(partition.size ?? 0),
          ));
        } else if (!preserve && (mount?.isNotEmpty ?? false) && format != null) {
          buffer.write(lang.confirmTableCreatedFormattedMounted(format, mount!));
        } else if (wipe && (mount?.isNotEmpty ?? false) && format != null) {
          buffer.write(lang.confirmTableFormattedMounted(format, mount!));
        } else if (wipe && format != null) {
          buffer.write(lang.confirmTableFormatted(format));
        } else if (mount?.isNotEmpty ?? false) {
          buffer.write(lang.confirmTableMounted(mount!));
        } else if (preserve) {
          buffer.write(lang.confirmTableUnchanged);
        }
        buffer.writeln();
      }
    }

    buffer.writeln();
    buffer.writeln('=' * 60);

    return buffer.toString();
  }

  String _formatByteSize(int size) {
    if (size < 1024) return '$size B';
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(1)} KB';
    if (size < 1024 * 1024 * 1024) {
      return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(size / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }
}
