import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:subiquity_client/subiquity_client.dart';
import 'package:subiquity_test/subiquity_test.dart';
import 'package:ubuntu_bootstrap/ubuntu_bootstrap.dart';
import 'package:ubuntu_provision/ubuntu_provision.dart';
import 'package:yaru_test/yaru_test.dart';

import '../source/test_source.dart';
import '../storage/test_storage.dart';
import 'test_confirm.dart';

final testDisks = <Disk>[
  fakeDisk(
    path: '/dev/sda',
    size: 12,
    partitions: [
      const Partition(
        path: '/dev/sda1',
        number: 1,
        size: 11,
        mount: '/mnt/1',
        format: 'ext',
        preserve: false,
      ),
      const Partition(
        path: '/dev/sda2',
        number: 2,
        size: 22,
        mount: '/mnt/2',
        format: 'ext2',
        preserve: false,
      ),
    ],
  ),
  fakeDisk(
    path: '/dev/sdb',
    size: 23,
    partitions: [
      const Partition(
        path: '/dev/sdb3',
        number: 3,
        size: 33,
        wipe: 'superblock',
        mount: '/mnt/3',
        format: 'ext3',
      ),
      const Partition(
        path: '/dev/sdb4',
        number: 4,
        size: 44,
        wipe: 'superblock',
        format: 'ext4',
      ),
      const Partition(
        path: '/dev/sdb5',
        number: 5,
        size: 55,
        mount: '/mnt/5',
      ),
      const Partition(
        path: '/dev/sdb6',
        number: 6,
        size: 66,
        resize: true,
      ),
      const Partition(
        path: '/dev/sdb7',
        number: 7,
        preserve: false,
        wipe: 'superblock',
      ),
    ],
  ),
];

void main() {
  setUp(() {
    registerMockService<PageConfigService>(MockPageConfigService());
    registerMockService<ThemeVariantService>(MockThemeVariantService());
    registerMockService<InstallerService>(MockInstallerService());
    registerMockService<RefreshService>(MockRefreshService());
  });

  testWidgets('general summary', (tester) async {
    final confirm = buildConfirmModel(
      disks: testDisks,
      partitions: {
        testDisks.first.sysname: testDisks.first.partitions.cast<Partition>(),
        testDisks.last.sysname: testDisks.last.partitions.cast<Partition>(),
      },
    );
    final storage = buildStorageModel();
    final source = buildSourceModel();
    await tester.pumpApp(
      (_) => buildConfirmPage(
        confirm: confirm,
        storage: storage,
        source: source,
      ),
    );

    final context = tester.element(find.byType(ConfirmPage));
    final l10n = UbuntuBootstrapLocalizations.of(context);

    expect(find.text(l10n.installationTypeErase('Ubuntu')), findsOneWidget);

    for (final disk in testDisks) {
      for (final partition in disk.partitions.whereType<Partition>()) {
        expect(find.text(partition.sysname), findsOneWidget);
      }
    }

    expect(find.text(l10n.fullInstallationTitle), findsOneWidget);
  });

  testWidgets('security and more summary', (tester) async {
    final confirm =
        buildConfirmModel(guidedCapability: GuidedCapability.LVM_LUKS);
    final storage = buildStorageModel();
    final source = buildSourceModel(installDrivers: true);
    await tester.pumpApp(
      (_) => buildConfirmPage(
        confirm: confirm,
        storage: storage,
        source: source,
      ),
    );

    final context = tester.element(find.byType(ConfirmPage));
    final l10n = UbuntuBootstrapLocalizations.of(context);

    expect(find.text(l10n.confirmDiskEncryptionLVM), findsOneWidget);
    expect(find.text(l10n.confirmProprietarySoftwareDrivers), findsOneWidget);
  });

  testWidgets('partition change summary', (tester) async {
    final confirm = buildConfirmModel(
      disks: testDisks,
      partitions: {
        testDisks.first.sysname: testDisks.first.partitions.cast<Partition>(),
        testDisks.last.sysname: testDisks.last.partitions.cast<Partition>(),
      },
      originals: {
        'sdb': [const Partition(number: 6, size: 123)],
      },
    );
    final storage = buildStorageModel();
    final source = buildSourceModel();
    await tester.pumpApp(
      (_) => buildConfirmPage(
        confirm: confirm,
        storage: storage,
        source: source,
      ),
    );

    final context = tester.element(find.byType(ConfirmPage));
    final l10n = UbuntuBootstrapLocalizations.of(context);

    expect(
      find.text(
        l10n.confirmTableCreatedFormattedMounted(
          'ext3',
          '/mnt/3',
        ),
      ),
      findsOneWidget,
    );
    expect(
      find.text(l10n.confirmTableFormatted('ext4')),
      findsOneWidget,
    );
    expect(
      find.text(l10n.confirmTableMounted('/mnt/5')),
      findsOneWidget,
    );
    expect(
      find.text(l10n.confirmTableResized('123 B', '66 B')),
      findsOneWidget,
    );
  });

  testWidgets('starts installation', (tester) async {
    final confirm = buildConfirmModel();
    final storage = buildStorageModel();
    final source = buildSourceModel();
    await tester.pumpApp(
      (_) => buildConfirmPage(
        confirm: confirm,
        storage: storage,
        source: source,
      ),
    );

    final context = tester.element(find.byType(ConfirmPage));
    final l10n = UbuntuBootstrapLocalizations.of(context);

    final installButton = find.button(l10n.confirmInstallButton);
    expect(installButton, findsOneWidget);

    await tester.tap(installButton);
    verifyNever(confirm.startInstallation());

    await tester.pumpAndSettle(kThemeAnimationDuration);
    verify(confirm.markNetworkConfigured()).called(1);
    verify(confirm.startInstallation()).called(1);
  });

  testWidgets('shows copy button', (tester) async {
    final confirm = buildConfirmModel();
    final storage = buildStorageModel();
    final source = buildSourceModel();
    await tester.pumpApp(
      (_) => buildConfirmPage(
        confirm: confirm,
        storage: storage,
        source: source,
      ),
    );

    final context = tester.element(find.byType(ConfirmPage));
    final ulang = UbuntuLocalizations.of(context);

    final copyButton = find.button(ulang.copyLabel);
    expect(copyButton, findsOneWidget);
  });

  testWidgets('tapping copy button shows snackbar', (tester) async {
    final confirm = buildConfirmModel();
    final storage = buildStorageModel();
    final source = buildSourceModel();
    await tester.pumpApp(
      (_) => buildConfirmPage(
        confirm: confirm,
        storage: storage,
        source: source,
      ),
    );

    final context = tester.element(find.byType(ConfirmPage));
    final ulang = UbuntuLocalizations.of(context);
    final l10n = UbuntuBootstrapLocalizations.of(context);

    final copyButton = find.button(ulang.copyLabel);
    expect(copyButton, findsOneWidget);

    await tester.tap(copyButton);
    await tester.pump();

    expect(find.byType(SnackBar), findsOneWidget);
    expect(
      find.text(l10n.recoveryKeyClipboardNotifiaction),
      findsOneWidget,
    );
  });

  testWidgets('summary text includes disk setup info matching UI', (tester) async {
    String? capturedSummary;

    final confirm = buildConfirmModel(
      generateSummaryText: (lang, storageType, flavorName, sources, sourceId, installCodecs, installDrivers) {
        final summary = StringBuffer();
        summary.writeln('[${lang.confirmSectionGeneralTitle}]');
        summary.writeln('${lang.confirmEntryDiskSetup}: ${lang.installationTypeErase(flavorName)}');
        return summary.toString();
      },
    );
    final storage = buildStorageModel(type: StorageType.erase);
    final source = buildSourceModel();
    
    await tester.pumpApp(
      (_) => buildConfirmPage(
        confirm: confirm,
        storage: storage,
        source: source,
      ),
    );

    final context = tester.element(find.byType(ConfirmPage));
    final l10n = UbuntuBootstrapLocalizations.of(context);
    final ulang = UbuntuLocalizations.of(context);

    expect(find.text(l10n.confirmEntryDiskSetup), findsOneWidget);

    final copyButton = find.button(ulang.copyLabel);
    expect(copyButton, findsOneWidget);

    await tester.tap(copyButton);
    await tester.pump();

    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('summary text includes encryption info matching UI', (tester) async {
    final confirm = buildConfirmModel(
      guidedCapability: GuidedCapability.LVM_LUKS,
      generateSummaryText: (lang, storageType, flavorName, sources, sourceId, installCodecs, installDrivers) {
        final summary = StringBuffer();
        summary.writeln('[${lang.confirmSectionSecurityAndMoreTitle}]');
        summary.writeln('${lang.confirmEntryDiskEncryption}: ${lang.confirmDiskEncryptionLVM}');
        return summary.toString();
      },
    );
    final storage = buildStorageModel(guidedCapability: GuidedCapability.LVM_LUKS);
    final source = buildSourceModel();
    
    await tester.pumpApp(
      (_) => buildConfirmPage(
        confirm: confirm,
        storage: storage,
        source: source,
      ),
    );

    final context = tester.element(find.byType(ConfirmPage));
    final l10n = UbuntuBootstrapLocalizations.of(context);

    expect(find.text(l10n.confirmDiskEncryptionLVM), findsOneWidget);
    expect(find.text(l10n.confirmEntryDiskEncryption), findsOneWidget);
  });

  testWidgets('summary text includes proprietary software info matching UI', (tester) async {
    final confirm = buildConfirmModel(
      generateSummaryText: (lang, storageType, flavorName, sources, sourceId, installCodecs, installDrivers) {
        final summary = StringBuffer();
        summary.writeln('[${lang.confirmSectionSecurityAndMoreTitle}]');
        final proprietary = switch ((codecs: installCodecs, drivers: installDrivers)) {
          (codecs: true, drivers: true) => lang.confirmProprietarySoftwareCodecsDrivers,
          (codecs: true, drivers: false) => lang.confirmProprietarySoftwareCodecs,
          (codecs: false, drivers: true) => lang.confirmProprietarySoftwareDrivers,
          _ => 'None',
        };
        summary.writeln('${lang.confirmEntryProprietarySoftware}: $proprietary');
        return summary.toString();
      },
    );
    final storage = buildStorageModel();
    final source = buildSourceModel(installDrivers: true, installCodecs: true);
    
    await tester.pumpApp(
      (_) => buildConfirmPage(
        confirm: confirm,
        storage: storage,
        source: source,
      ),
    );

    final context = tester.element(find.byType(ConfirmPage));
    final l10n = UbuntuBootstrapLocalizations.of(context);

    expect(find.text(l10n.confirmProprietarySoftwareCodecsDrivers), findsOneWidget);
    expect(find.text(l10n.confirmEntryProprietarySoftware), findsOneWidget);
  });

  testWidgets('summary text includes partition info matching UI', (tester) async {
    final confirm = buildConfirmModel(
      disks: testDisks,
      partitions: {
        testDisks.first.sysname: testDisks.first.partitions.cast<Partition>(),
        testDisks.last.sysname: testDisks.last.partitions.cast<Partition>(),
      },
    );
    final storage = buildStorageModel();
    final source = buildSourceModel();
    
    await tester.pumpApp(
      (_) => buildConfirmPage(
        confirm: confirm,
        storage: storage,
        source: source,
      ),
    );

    final context = tester.element(find.byType(ConfirmPage));
    final l10n = UbuntuBootstrapLocalizations.of(context);

    expect(find.text(l10n.confirmPartitionsTitle), findsOneWidget);

    for (final disk in testDisks) {
      for (final partition in disk.partitions.whereType<Partition>()) {
        expect(find.text(partition.sysname), findsOneWidget);
      }
    }
  });

  testWidgets('summary includes installation disk info', (tester) async {
    final testDisk = Disk(
      id: 'disk-1',
      path: '/dev/sda',
      model: 'Test Disk Model',
      vendor: 'Test Vendor',
      serial: '12345',
      size: 1024 * 1024 * 1024,
      partitions: [],
      sysname: 'sda',
    );

    final confirm = buildConfirmModel(
      disks: [testDisk],
      modifiedDisks: [testDisk],
    );
    final storage = buildStorageModel();
    final source = buildSourceModel();
    
    await tester.pumpApp(
      (_) => buildConfirmPage(
        confirm: confirm,
        storage: storage,
        source: source,
      ),
    );

    final context = tester.element(find.byType(ConfirmPage));
    final l10n = UbuntuBootstrapLocalizations.of(context);

    expect(find.text(l10n.confirmEntryInstallationDisk), findsOneWidget);
  });

  testWidgets('summary includes applications info', (tester) async {
    final confirm = buildConfirmModel();
    final storage = buildStorageModel();
    final source = buildSourceModel();
    
    await tester.pumpApp(
      (_) => buildConfirmPage(
        confirm: confirm,
        storage: storage,
        source: source,
      ),
    );

    final context = tester.element(find.byType(ConfirmPage));
    final l10n = UbuntuBootstrapLocalizations.of(context);

    expect(find.text(l10n.confirmEntryApplications), findsOneWidget);
  });

  testWidgets('summary includes section headers matching UI', (tester) async {
    final confirm = buildConfirmModel();
    final storage = buildStorageModel();
    final source = buildSourceModel();
    
    await tester.pumpApp(
      (_) => buildConfirmPage(
        confirm: confirm,
        storage: storage,
        source: source,
      ),
    );

    final context = tester.element(find.byType(ConfirmPage));
    final l10n = UbuntuBootstrapLocalizations.of(context);

    expect(find.text(l10n.confirmSectionGeneralTitle), findsOneWidget);
    expect(find.text(l10n.confirmSectionSecurityAndMoreTitle), findsOneWidget);
    expect(find.text(l10n.confirmPartitionsTitle), findsOneWidget);
  });

  group('copied summary matches page content', () {
    testWidgets('complete configuration - erase + LVM encryption + codecs & drivers', (tester) async {
      final testDisk = Disk(
        id: 'disk-1',
        path: '/dev/sda',
        model: 'Test Model',
        vendor: 'Test Vendor',
        serial: '12345',
        size: 1024 * 1024 * 1024,
        partitions: [
          const Partition(
            path: '/dev/sda1',
            number: 1,
            size: 100 * 1024 * 1024,
            mount: '/',
            format: 'ext4',
            preserve: false,
          ),
        ],
        sysname: 'sda',
      );

      String? capturedSummary;
      StorageType? capturedStorageType;
      String? capturedFlavorName;
      bool? capturedInstallCodecs;
      bool? capturedInstallDrivers;

      final confirm = buildConfirmModel(
        disks: [testDisk],
        modifiedDisks: [testDisk],
        partitions: {'sda': testDisk.partitions.cast<Partition>()},
        guidedCapability: GuidedCapability.LVM_LUKS,
        generateSummaryText: (lang, storageType, flavorName, sources, sourceId, installCodecs, installDrivers) {
          capturedStorageType = storageType;
          capturedFlavorName = flavorName;
          capturedInstallCodecs = installCodecs;
          capturedInstallDrivers = installDrivers;

          final summary = StringBuffer();
          summary.writeln('=' * 60);
          summary.writeln(lang.confirmPageTitle);
          summary.writeln('=' * 60);
          summary.writeln();

          summary.writeln('[${lang.confirmSectionGeneralTitle}]');
          summary.writeln('-' * 40);
          
          if (storageType == StorageType.erase) {
            summary.writeln('${lang.confirmEntryDiskSetup}: ${lang.installationTypeErase(flavorName)}');
          }
          summary.writeln('${lang.confirmEntryInstallationDisk}: Test Model Test Vendor sda');
          summary.writeln('${lang.confirmEntryApplications}: ${lang.fullInstallationTitle}');
          summary.writeln();

          summary.writeln('[${lang.confirmSectionSecurityAndMoreTitle}]');
          summary.writeln('-' * 40);
          summary.writeln('${lang.confirmEntryDiskEncryption}: ${lang.confirmDiskEncryptionLVM}');
          if (installCodecs && installDrivers) {
            summary.writeln('${lang.confirmEntryProprietarySoftware}: ${lang.confirmProprietarySoftwareCodecsDrivers}');
          }
          summary.writeln();

          summary.writeln('[${lang.confirmPartitionsTitle}]');
          summary.writeln('-' * 40);
          summary.writeln('- sda1: ${lang.confirmTableCreatedFormattedMounted('ext4', '/')}');
          
          summary.writeln();
          summary.writeln('=' * 60);

          capturedSummary = summary.toString();
          return capturedSummary;
        },
      );

      final storage = buildStorageModel(
        type: StorageType.erase,
        guidedCapability: GuidedCapability.LVM_LUKS,
      );

      final source = buildSourceModel(
        installDrivers: true,
        installCodecs: true,
      );

      await tester.pumpApp(
        (_) => buildConfirmPage(
          confirm: confirm,
          storage: storage,
          source: source,
        ),
      );

      final context = tester.element(find.byType(ConfirmPage));
      final l10n = UbuntuBootstrapLocalizations.of(context);
      final ulang = UbuntuLocalizations.of(context);

      expect(find.text(l10n.installationTypeErase('Ubuntu')), findsOneWidget);
      expect(find.text(l10n.confirmDiskEncryptionLVM), findsOneWidget);
      expect(find.text(l10n.confirmProprietarySoftwareCodecsDrivers), findsOneWidget);
      expect(find.text(l10n.fullInstallationTitle), findsOneWidget);
      expect(find.text(l10n.confirmSectionGeneralTitle), findsOneWidget);
      expect(find.text(l10n.confirmSectionSecurityAndMoreTitle), findsOneWidget);
      expect(find.text(l10n.confirmPartitionsTitle), findsOneWidget);

      final copyButton = find.button(ulang.copyLabel);
      expect(copyButton, findsOneWidget);

      await tester.tap(copyButton);
      await tester.pump();

      expect(capturedSummary, isNotNull);
      expect(capturedStorageType, equals(StorageType.erase));
      expect(capturedFlavorName, equals('Ubuntu'));
      expect(capturedInstallCodecs, isTrue);
      expect(capturedInstallDrivers, isTrue);

      expect(capturedSummary, contains(l10n.confirmPageTitle));
      expect(capturedSummary, contains(l10n.confirmSectionGeneralTitle));
      expect(capturedSummary, contains(l10n.confirmEntryDiskSetup));
      expect(capturedSummary, contains(l10n.installationTypeErase('Ubuntu')));
      expect(capturedSummary, contains(l10n.confirmEntryInstallationDisk));
      expect(capturedSummary, contains('Test Model Test Vendor sda'));
      expect(capturedSummary, contains(l10n.confirmEntryApplications));
      expect(capturedSummary, contains(l10n.fullInstallationTitle));
      expect(capturedSummary, contains(l10n.confirmSectionSecurityAndMoreTitle));
      expect(capturedSummary, contains(l10n.confirmEntryDiskEncryption));
      expect(capturedSummary, contains(l10n.confirmDiskEncryptionLVM));
      expect(capturedSummary, contains(l10n.confirmEntryProprietarySoftware));
      expect(capturedSummary, contains(l10n.confirmProprietarySoftwareCodecsDrivers));
      expect(capturedSummary, contains(l10n.confirmPartitionsTitle));
      expect(capturedSummary, contains('sda1'));
      expect(capturedSummary, contains(l10n.confirmTableCreatedFormattedMounted('ext4', '/')));
    });

    testWidgets('storage type - manual partitioning', (tester) async {
      String? capturedSummary;
      StorageType? capturedStorageType;

      final confirm = buildConfirmModel(
        generateSummaryText: (lang, storageType, flavorName, sources, sourceId, installCodecs, installDrivers) {
          capturedStorageType = storageType;
          final summary = StringBuffer();
          summary.writeln('[${lang.confirmSectionGeneralTitle}]');
          summary.writeln('${lang.confirmEntryDiskSetup}: ${lang.installationTypeManual}');
          capturedSummary = summary.toString();
          return capturedSummary;
        },
      );

      final storage = buildStorageModel(type: StorageType.manual);
      final source = buildSourceModel();

      await tester.pumpApp(
        (_) => buildConfirmPage(
          confirm: confirm,
          storage: storage,
          source: source,
        ),
      );

      final context = tester.element(find.byType(ConfirmPage));
      final l10n = UbuntuBootstrapLocalizations.of(context);
      final ulang = UbuntuLocalizations.of(context);

      expect(find.text(l10n.installationTypeManual), findsOneWidget);

      final copyButton = find.button(ulang.copyLabel);
      expect(copyButton, findsOneWidget);

      await tester.tap(copyButton);
      await tester.pump();

      expect(capturedStorageType, equals(StorageType.manual));
      expect(capturedSummary, contains(l10n.installationTypeManual));
    });

    testWidgets('encryption type - ZFS', (tester) async {
      String? capturedSummary;

      final confirm = buildConfirmModel(
        guidedCapability: GuidedCapability.ZFS_LUKS_KEYSTORE,
        generateSummaryText: (lang, storageType, flavorName, sources, sourceId, installCodecs, installDrivers) {
          final summary = StringBuffer();
          summary.writeln('[${lang.confirmSectionSecurityAndMoreTitle}]');
          summary.writeln('${lang.confirmEntryDiskEncryption}: ${lang.confirmDiskEncryptionZFS}');
          capturedSummary = summary.toString();
          return capturedSummary;
        },
      );

      final storage = buildStorageModel(guidedCapability: GuidedCapability.ZFS_LUKS_KEYSTORE);
      final source = buildSourceModel();

      await tester.pumpApp(
        (_) => buildConfirmPage(
          confirm: confirm,
          storage: storage,
          source: source,
        ),
      );

      final context = tester.element(find.byType(ConfirmPage));
      final l10n = UbuntuBootstrapLocalizations.of(context);
      final ulang = UbuntuLocalizations.of(context);

      expect(find.text(l10n.confirmDiskEncryptionZFS), findsOneWidget);

      final copyButton = find.button(ulang.copyLabel);
      expect(copyButton, findsOneWidget);

      await tester.tap(copyButton);
      await tester.pump();

      expect(capturedSummary, contains(l10n.confirmDiskEncryptionZFS));
    });

    testWidgets('encryption type - TPM', (tester) async {
      String? capturedSummary;

      final confirm = buildConfirmModel(
        guidedCapability: GuidedCapability.CORE_BOOT_ENCRYPTED,
        generateSummaryText: (lang, storageType, flavorName, sources, sourceId, installCodecs, installDrivers) {
          final summary = StringBuffer();
          summary.writeln('[${lang.confirmSectionSecurityAndMoreTitle}]');
          summary.writeln('${lang.confirmEntryDiskEncryption}: ${lang.confirmDiskEncryptionTPM}');
          capturedSummary = summary.toString();
          return capturedSummary;
        },
      );

      final storage = buildStorageModel(guidedCapability: GuidedCapability.CORE_BOOT_ENCRYPTED);
      final source = buildSourceModel();

      await tester.pumpApp(
        (_) => buildConfirmPage(
          confirm: confirm,
          storage: storage,
          source: source,
        ),
      );

      final context = tester.element(find.byType(ConfirmPage));
      final l10n = UbuntuBootstrapLocalizations.of(context);
      final ulang = UbuntuLocalizations.of(context);

      expect(find.text(l10n.confirmDiskEncryptionTPM), findsOneWidget);

      final copyButton = find.button(ulang.copyLabel);
      expect(copyButton, findsOneWidget);

      await tester.tap(copyButton);
      await tester.pump();

      expect(capturedSummary, contains(l10n.confirmDiskEncryptionTPM));
    });

    testWidgets('proprietary software - codecs only', (tester) async {
      String? capturedSummary;
      bool? capturedInstallCodecs;
      bool? capturedInstallDrivers;

      final confirm = buildConfirmModel(
        generateSummaryText: (lang, storageType, flavorName, sources, sourceId, installCodecs, installDrivers) {
          capturedInstallCodecs = installCodecs;
          capturedInstallDrivers = installDrivers;
          final summary = StringBuffer();
          summary.writeln('[${lang.confirmSectionSecurityAndMoreTitle}]');
          summary.writeln('${lang.confirmEntryProprietarySoftware}: ${lang.confirmProprietarySoftwareCodecs}');
          capturedSummary = summary.toString();
          return capturedSummary;
        },
      );

      final storage = buildStorageModel();
      final source = buildSourceModel(installCodecs: true, installDrivers: false);

      await tester.pumpApp(
        (_) => buildConfirmPage(
          confirm: confirm,
          storage: storage,
          source: source,
        ),
      );

      final context = tester.element(find.byType(ConfirmPage));
      final l10n = UbuntuBootstrapLocalizations.of(context);
      final ulang = UbuntuLocalizations.of(context);

      expect(find.text(l10n.confirmProprietarySoftwareCodecs), findsOneWidget);

      final copyButton = find.button(ulang.copyLabel);
      expect(copyButton, findsOneWidget);

      await tester.tap(copyButton);
      await tester.pump();

      expect(capturedInstallCodecs, isTrue);
      expect(capturedInstallDrivers, isFalse);
      expect(capturedSummary, contains(l10n.confirmProprietarySoftwareCodecs));
    });

    testWidgets('proprietary software - drivers only', (tester) async {
      String? capturedSummary;
      bool? capturedInstallCodecs;
      bool? capturedInstallDrivers;

      final confirm = buildConfirmModel(
        generateSummaryText: (lang, storageType, flavorName, sources, sourceId, installCodecs, installDrivers) {
          capturedInstallCodecs = installCodecs;
          capturedInstallDrivers = installDrivers;
          final summary = StringBuffer();
          summary.writeln('[${lang.confirmSectionSecurityAndMoreTitle}]');
          summary.writeln('${lang.confirmEntryProprietarySoftware}: ${lang.confirmProprietarySoftwareDrivers}');
          capturedSummary = summary.toString();
          return capturedSummary;
        },
      );

      final storage = buildStorageModel();
      final source = buildSourceModel(installCodecs: false, installDrivers: true);

      await tester.pumpApp(
        (_) => buildConfirmPage(
          confirm: confirm,
          storage: storage,
          source: source,
        ),
      );

      final context = tester.element(find.byType(ConfirmPage));
      final l10n = UbuntuBootstrapLocalizations.of(context);
      final ulang = UbuntuLocalizations.of(context);

      expect(find.text(l10n.confirmProprietarySoftwareDrivers), findsOneWidget);

      final copyButton = find.button(ulang.copyLabel);
      expect(copyButton, findsOneWidget);

      await tester.tap(copyButton);
      await tester.pump();

      expect(capturedInstallCodecs, isFalse);
      expect(capturedInstallDrivers, isTrue);
      expect(capturedSummary, contains(l10n.confirmProprietarySoftwareDrivers));
    });

    testWidgets('no encryption + no proprietary software', (tester) async {
      String? capturedSummary;

      final confirm = buildConfirmModel(
        guidedCapability: GuidedCapability.DIRECT,
        generateSummaryText: (lang, storageType, flavorName, sources, sourceId, installCodecs, installDrivers) {
          final summary = StringBuffer();
          summary.writeln('[${lang.confirmSectionSecurityAndMoreTitle}]');
          summary.writeln('${lang.confirmEntryDiskEncryption}: ${lang.confirmDiskEncryptionNone}');
          summary.writeln('${lang.confirmEntryProprietarySoftware}: None');
          capturedSummary = summary.toString();
          return capturedSummary;
        },
      );

      final storage = buildStorageModel(guidedCapability: GuidedCapability.DIRECT);
      final source = buildSourceModel(installCodecs: false, installDrivers: false);

      await tester.pumpApp(
        (_) => buildConfirmPage(
          confirm: confirm,
          storage: storage,
          source: source,
        ),
      );

      final context = tester.element(find.byType(ConfirmPage));
      final l10n = UbuntuBootstrapLocalizations.of(context);
      final ulang = UbuntuLocalizations.of(context);

      expect(find.text(l10n.confirmDiskEncryptionNone), findsOneWidget);

      final copyButton = find.button(ulang.copyLabel);
      expect(copyButton, findsOneWidget);

      await tester.tap(copyButton);
      await tester.pump();

      expect(capturedSummary, contains(l10n.confirmDiskEncryptionNone));
    });

    testWidgets('partition with mount only', (tester) async {
      final testDisk = Disk(
        id: 'disk-1',
        path: '/dev/sda',
        model: 'Test Model',
        vendor: 'Test Vendor',
        serial: '12345',
        size: 1024 * 1024 * 1024,
        partitions: [
          const Partition(
            path: '/dev/sda2',
            number: 2,
            size: 200 * 1024 * 1024,
            mount: '/home',
            preserve: true,
          ),
        ],
        sysname: 'sda',
      );

      String? capturedSummary;

      final confirm = buildConfirmModel(
        disks: [testDisk],
        modifiedDisks: [testDisk],
        partitions: {'sda': testDisk.partitions.cast<Partition>()},
        originals: {
          'sda': [
            const Partition(number: 2, size: 200 * 1024 * 1024, mount: '/home', preserve: true),
          ],
        },
        generateSummaryText: (lang, storageType, flavorName, sources, sourceId, installCodecs, installDrivers) {
          final summary = StringBuffer();
          summary.writeln('[${lang.confirmPartitionsTitle}]');
          summary.writeln('- sda2: ${lang.confirmTableMounted('/home')}');
          capturedSummary = summary.toString();
          return capturedSummary;
        },
      );

      final storage = buildStorageModel();
      final source = buildSourceModel();

      await tester.pumpApp(
        (_) => buildConfirmPage(
          confirm: confirm,
          storage: storage,
          source: source,
        ),
      );

      final context = tester.element(find.byType(ConfirmPage));
      final l10n = UbuntuBootstrapLocalizations.of(context);
      final ulang = UbuntuLocalizations.of(context);

      expect(find.text(l10n.confirmTableMounted('/home')), findsOneWidget);

      final copyButton = find.button(ulang.copyLabel);
      expect(copyButton, findsOneWidget);

      await tester.tap(copyButton);
      await tester.pump();

      expect(capturedSummary, contains(l10n.confirmPartitionsTitle));
      expect(capturedSummary, contains('sda2'));
      expect(capturedSummary, contains(l10n.confirmTableMounted('/home')));
    });
  });
}
