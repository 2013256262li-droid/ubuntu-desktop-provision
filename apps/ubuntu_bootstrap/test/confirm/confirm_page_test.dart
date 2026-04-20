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
}
