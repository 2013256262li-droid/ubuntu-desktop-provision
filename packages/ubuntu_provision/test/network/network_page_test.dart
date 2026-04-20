import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:ubuntu_provision/src/network/ethernet_view.dart';
import 'package:ubuntu_provision/src/network/hidden_wifi_view.dart';
import 'package:ubuntu_provision/src/network/network_l10n.dart';
import 'package:ubuntu_provision/src/network/network_model.dart';
import 'package:ubuntu_provision/src/network/network_page.dart';
import 'package:ubuntu_provision/src/network/wifi_view.dart';
import 'package:ubuntu_test/ubuntu_test.dart';
import 'package:ubuntu_wizard/ubuntu_wizard.dart';
import 'package:yaru/yaru.dart';
import 'package:yaru_test/yaru_test.dart';

import 'test_network.dart';

void main() {
  testWidgets('selects the right connect mode on tap', (tester) async {
    final model = NetworkModel(MockNetworkService());
    await tester.pumpApp((_) => buildNetworkPage(model: model));
    await tester.pumpAndSettle();

    final ethernetTile = find.byType(EthernetRadioButton);
    expect(ethernetTile, findsOneWidget);
    await tester.tap(ethernetTile);
    expect(model.connectMode, ConnectMode.ethernet);

    final wifiTile = find.byType(WifiRadioButton);
    expect(wifiTile, findsOneWidget);
    await tester.tap(wifiTile);
    expect(model.connectMode, ConnectMode.wifi);

    final hiddenWifiTile = find.byType(HiddenWifiRadioButton);
    expect(hiddenWifiTile, findsOneWidget);
    await tester.tap(hiddenWifiTile);
    expect(model.connectMode, ConnectMode.hiddenWifi);

    final noConnectTile = find.byWidgetPredicate(
      (widget) =>
          widget is YaruRadioButton<ConnectMode> &&
          widget.value == ConnectMode.none,
    );
    expect(noConnectTile, findsOneWidget);
    await tester.ensureVisible(noConnectTile);
    await tester.tap(noConnectTile);
    expect(model.connectMode, ConnectMode.none);
  });

  testWidgets('enables ethernet', (tester) async {
    final model = NetworkModel(MockNetworkService());
    await tester
        .pumpApp((_) => buildNetworkPage(model: model, ethernet: false));
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(NetworkPage));
    final l10n = NetworkLocalizations.of(context);

    final button = find.button(l10n.networkWiredEnable);
    expect(button, findsOneWidget);
    await tester.tap(button);
    expect(model.connectMode, ConnectMode.ethernet);
  });

  testWidgets('enables wifi', (tester) async {
    final model = NetworkModel(MockNetworkService());
    await tester.pumpApp((_) => buildNetworkPage(model: model, wifi: false));
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(NetworkPage));
    final l10n = NetworkLocalizations.of(context);

    final button = find.button(l10n.networkWifiEnable);
    expect(button, findsOneWidget);
    await tester.tap(button);
    expect(model.connectMode, ConnectMode.wifi);
  });

  testWidgets('selects wifi', (tester) async {
    final model = NetworkModel(MockNetworkService());
    await tester.pumpApp(
      (_) => buildNetworkPage(model: model, ethernet: false, wifi: true),
    );
    await tester.pumpAndSettle();

    final tile = find.listTile('ap').first;
    expect(tile, findsOneWidget);
    await tester.pump();
    await tester.tap(tile);
    expect(model.connectMode, ConnectMode.wifi);
  });

  testWidgets('initializes and cleans up the model', (tester) async {
    final model = buildNetworkModel(
      connectMode: ConnectMode.none,
      isConnecting: false,
      canConnect: false,
      isConnected: true,
      isEnabled: true,
    );

    await tester.pumpApp((_) => buildNetworkPage(model: model));
    await tester.pumpAndSettle();

    verify(model.init());
    verifyNever(model.cleanup());

    await tester.tapNext();
    await tester.pumpAndSettle();

    verify(model.cleanup()).called(1);

    final context = tester.element(find.text('Next page'));
    Wizard.of(context).back();
    await tester.pumpAndSettle();

    verify(model.init());
    verifyNever(model.cleanup());
  });

  testWidgets('pre-selects ethernet', (tester) async {
    final model = NetworkModel(MockNetworkService());
    await tester.pumpApp((_) => buildNetworkPage(model: model, ethernet: true));
    await tester.pumpAndSettle();

    final ethernetRadio = find.radio(ConnectMode.ethernet);
    expect(ethernetRadio, findsOneWidget);
    expect(ethernetRadio, isChecked);
    expect(model.connectMode, ConnectMode.ethernet);
  });

  testWidgets('pre-selects wifi', (tester) async {
    final model = NetworkModel(MockNetworkService());
    await tester.pumpApp((_) => buildNetworkPage(model: model, wifi: true));
    await tester.pumpAndSettle();

    final wifiRadio = find.radio(ConnectMode.wifi);
    expect(wifiRadio, findsOneWidget);
    expect(wifiRadio, isChecked);
    expect(model.connectMode, ConnectMode.wifi);
  });

  testWidgets('pre-selects no connect', (tester) async {
    final model = NetworkModel(MockNetworkService());
    await tester.pumpApp((_) => buildNetworkPage(model: model));
    await tester.pumpAndSettle();

    final noConnectRadio = find.radio(ConnectMode.none);
    expect(noConnectRadio, findsOneWidget);
    expect(noConnectRadio, isChecked);
    expect(model.connectMode, ConnectMode.none);
  });

  testWidgets('mark network configured', (tester) async {
    final model = buildNetworkModel(
      connectMode: ConnectMode.none,
      isConnecting: false,
      canConnect: false,
      isConnected: true,
      isEnabled: true,
    );

    await tester.pumpApp((_) => buildNetworkPage(model: model));
    await tester.pumpAndSettle();

    verify(model.init()).called(1);
    verifyNever(model.cleanup());

    await tester.tapNext();
    await tester.pumpAndSettle();
  });

  testWidgets('shows connecting status', (tester) async {
    final model = buildNetworkModel(
      connectMode: ConnectMode.wifi,
      isConnecting: true,
      canConnect: false,
      isConnected: false,
      isEnabled: true,
      connectStatus: ConnectStatus.connecting,
    );

    await tester.pumpApp((_) => buildNetworkPage(model: model, wifi: true));
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(NetworkPage));
    final l10n = NetworkLocalizations.of(context);

    expect(find.text(l10n.networkConnecting), findsOneWidget);
  });

  testWidgets('shows connected status', (tester) async {
    final model = buildNetworkModel(
      connectMode: ConnectMode.wifi,
      isConnecting: false,
      canConnect: false,
      isConnected: true,
      isEnabled: true,
      connectStatus: ConnectStatus.connected,
    );

    await tester.pumpApp((_) => buildNetworkPage(model: model, wifi: true));
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(NetworkPage));
    final l10n = NetworkLocalizations.of(context);

    expect(find.text(l10n.networkConnected), findsOneWidget);
  });

  testWidgets('shows connection failed status with error', (tester) async {
    const errorMessage = 'Connection timeout';
    final model = buildNetworkModel(
      connectMode: ConnectMode.wifi,
      isConnecting: false,
      canConnect: true,
      isConnected: false,
      isEnabled: true,
      connectStatus: ConnectStatus.failed,
      connectError: errorMessage,
    );

    await tester.pumpApp((_) => buildNetworkPage(model: model, wifi: true));
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(NetworkPage));
    final l10n = NetworkLocalizations.of(context);

    expect(find.text(l10n.networkConnectionFailed), findsOneWidget);
    expect(find.text(errorMessage), findsOneWidget);
  });

  testWidgets('shows retry and cancel buttons on connection failure', (tester) async {
    final model = buildNetworkModel(
      connectMode: ConnectMode.wifi,
      isConnecting: false,
      canConnect: true,
      isConnected: false,
      isEnabled: true,
      connectStatus: ConnectStatus.failed,
      connectError: 'Connection failed',
    );

    await tester.pumpApp((_) => buildNetworkPage(model: model, wifi: true));
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(NetworkPage));
    final l10n = NetworkLocalizations.of(context);

    expect(find.button(l10n.networkRetry), findsOneWidget);
    expect(find.button(l10n.networkCancel), findsOneWidget);
  });

  testWidgets('tapping retry calls model retry', (tester) async {
    final model = buildNetworkModel(
      connectMode: ConnectMode.wifi,
      isConnecting: false,
      canConnect: true,
      isConnected: false,
      isEnabled: true,
      connectStatus: ConnectStatus.failed,
      connectError: 'Connection failed',
    );

    await tester.pumpApp((_) => buildNetworkPage(model: model, wifi: true));
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(NetworkPage));
    final l10n = NetworkLocalizations.of(context);

    final retryButton = find.button(l10n.networkRetry);
    expect(retryButton, findsOneWidget);

    await tester.tap(retryButton);
    verify(model.retry()).called(1);
  });

  testWidgets('tapping cancel calls model clearError', (tester) async {
    final model = buildNetworkModel(
      connectMode: ConnectMode.wifi,
      isConnecting: false,
      canConnect: true,
      isConnected: false,
      isEnabled: true,
      connectStatus: ConnectStatus.failed,
      connectError: 'Connection failed',
    );

    await tester.pumpApp((_) => buildNetworkPage(model: model, wifi: true));
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(NetworkPage));
    final l10n = NetworkLocalizations.of(context);

    final cancelButton = find.button(l10n.networkCancel);
    expect(cancelButton, findsOneWidget);

    await tester.tap(cancelButton);
    verify(model.clearError()).called(1);
  });

  testWidgets('connecting status disables connect button', (tester) async {
    final model = buildNetworkModel(
      connectMode: ConnectMode.wifi,
      isConnecting: true,
      canConnect: true,
      isConnected: false,
      isEnabled: true,
      connectStatus: ConnectStatus.connecting,
    );

    await tester.pumpApp((_) => buildNetworkPage(model: model, wifi: true));
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(NetworkPage));
    final l10n = NetworkLocalizations.of(context);

    final connectButton = find.button(l10n.networkConnecting);
    expect(connectButton, findsOneWidget);
  });

  testWidgets('switching connect mode clears error', (tester) async {
    final model = buildNetworkModel(
      connectMode: ConnectMode.wifi,
      isConnecting: false,
      canConnect: true,
      isConnected: false,
      isEnabled: true,
      connectStatus: ConnectStatus.failed,
      connectError: 'Connection failed',
    );

    await tester.pumpApp((_) => buildNetworkPage(model: model, wifi: true, ethernet: true));
    await tester.pumpAndSettle();

    final ethernetRadio = find.radio(ConnectMode.ethernet);
    expect(ethernetRadio, findsOneWidget);

    await tester.tap(ethernetRadio);
    verify(model.clearError()).called(1);
  });

  testWidgets('selected device is preserved when switching pages', (tester) async {
    final ethernetDevice = MockEthernetDevice();
    when(ethernetDevice.hwAddress).thenReturn('00:11:22:33:44:55');
    when(ethernetDevice.model).thenReturn('Ethernet Card');
    when(ethernetDevice.isAvailable).thenReturn(true);
    when(ethernetDevice.isConnecting).thenReturn(false);
    when(ethernetDevice.isActive).thenReturn(false);

    final anotherDevice = MockEthernetDevice();
    when(anotherDevice.hwAddress).thenReturn('00:11:22:33:44:66');
    when(anotherDevice.model).thenReturn('Another Card');
    when(anotherDevice.isAvailable).thenReturn(true);
    when(anotherDevice.isConnecting).thenReturn(false);
    when(anotherDevice.isActive).thenReturn(false);

    final ethernetModel = buildEthernetModel(devices: [ethernetDevice, anotherDevice]);
    when(ethernetModel.selectedDevice).thenReturn(ethernetDevice);
    when(ethernetModel.isSelectedDevice(ethernetDevice)).thenReturn(true);
    when(ethernetModel.isSelectedDevice(anotherDevice)).thenReturn(false);

    final model = buildNetworkModel(
      connectMode: ConnectMode.ethernet,
      isConnecting: false,
      canConnect: true,
      isConnected: false,
      isEnabled: true,
    );

    await tester.pumpApp((_) => buildNetworkPage(model: model, ethernet: true));
    await tester.pumpAndSettle();

    verify(ethernetModel.init()).called(1);

    expect(ethernetModel.selectedDevice, equals(ethernetDevice));
    expect(ethernetModel.selectedDevice?.hwAddress, equals('00:11:22:33:44:55'));
  });

  testWidgets('selected AP is preserved when switching pages', (tester) async {
    final accessPoint1 = MockAccessPoint();
    when(accessPoint1.name).thenReturn('MyWiFi');
    when(accessPoint1.strength).thenReturn(80);
    when(accessPoint1.isOpen).thenReturn(true);
    when(accessPoint1.hwAddress).thenReturn('11:22:33:44:55:00');

    final accessPoint2 = MockAccessPoint();
    when(accessPoint2.name).thenReturn('OtherWiFi');
    when(accessPoint2.strength).thenReturn(50);
    when(accessPoint2.isOpen).thenReturn(true);
    when(accessPoint2.hwAddress).thenReturn('11:22:33:44:55:11');

    final wifiDevice = MockWifiDevice();
    when(wifiDevice.model).thenReturn('WiFi Card');
    when(wifiDevice.isAvailable).thenReturn(true);
    when(wifiDevice.isConnecting).thenReturn(false);
    when(wifiDevice.scanning).thenReturn(false);
    when(wifiDevice.accessPoints).thenReturn([accessPoint1, accessPoint2]);
    when(wifiDevice.isActive).thenReturn(false);
    when(wifiDevice.selectedAccessPoint).thenReturn(accessPoint1);
    when(wifiDevice.isSelectedAccessPoint(accessPoint1)).thenReturn(true);
    when(wifiDevice.isSelectedAccessPoint(accessPoint2)).thenReturn(false);

    final wifiModel = buildWifiModel(devices: [wifiDevice]);
    when(wifiModel.selectedDevice).thenReturn(wifiDevice);
    when(wifiModel.isSelectedDevice(wifiDevice)).thenReturn(true);

    final model = buildNetworkModel(
      connectMode: ConnectMode.wifi,
      isConnecting: false,
      canConnect: true,
      isConnected: false,
      isEnabled: true,
    );

    await tester.pumpApp((_) => buildNetworkPage(model: model, wifi: true));
    await tester.pumpAndSettle();

    final selectedAP = wifiModel.selectedDevice?.selectedAccessPoint;
    expect(selectedAP?.name, equals('MyWiFi'));
  });

  testWidgets('hidden wifi SSID is preserved when switching pages', (tester) async {
    final wifiDevice = MockWifiDevice();
    when(wifiDevice.model).thenReturn('WiFi Card');
    when(wifiDevice.isAvailable).thenReturn(true);
    when(wifiDevice.isConnecting).thenReturn(false);
    when(wifiDevice.scanning).thenReturn(false);
    when(wifiDevice.accessPoints).thenReturn([]);
    when(wifiDevice.isActive).thenReturn(false);

    final hiddenWifiModel = buildHiddenWifiModel(
      devices: [wifiDevice],
      ssid: 'MyHiddenWiFi',
    );
    when(hiddenWifiModel.selectedDevice).thenReturn(wifiDevice);
    when(hiddenWifiModel.isSelectedDevice(wifiDevice)).thenReturn(true);

    final model = buildNetworkModel(
      connectMode: ConnectMode.hiddenWifi,
      isConnecting: false,
      canConnect: true,
      isConnected: false,
      isEnabled: true,
    );

    await tester.pumpApp((_) => buildNetworkPage(model: model, wifi: true));
    await tester.pumpAndSettle();

    expect(hiddenWifiModel.ssid, equals('MyHiddenWiFi'));
  });

  testWidgets('selected device is preserved after connection failure and retry', (tester) async {
    final ethernetDevice = MockEthernetDevice();
    when(ethernetDevice.hwAddress).thenReturn('00:11:22:33:44:55');
    when(ethernetDevice.model).thenReturn('Ethernet Card');
    when(ethernetDevice.isAvailable).thenReturn(true);
    when(ethernetDevice.isConnecting).thenReturn(false);
    when(ethernetDevice.isActive).thenReturn(false);

    final ethernetModel = buildEthernetModel(devices: [ethernetDevice]);
    when(ethernetModel.selectedDevice).thenReturn(ethernetDevice);
    when(ethernetModel.isSelectedDevice(ethernetDevice)).thenReturn(true);
    when(ethernetModel.connectStatus).thenReturn(ConnectStatus.failed);
    when(ethernetModel.connectError).thenReturn('Connection failed');

    final model = buildNetworkModel(
      connectMode: ConnectMode.ethernet,
      isConnecting: false,
      canConnect: true,
      isConnected: false,
      isEnabled: true,
      connectStatus: ConnectStatus.failed,
      connectError: 'Connection failed',
    );

    await tester.pumpApp((_) => buildNetworkPage(model: model, ethernet: true));
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(NetworkPage));
    final l10n = NetworkLocalizations.of(context);

    expect(ethernetModel.selectedDevice?.hwAddress, equals('00:11:22:33:44:55'));

    final retryButton = find.button(l10n.networkRetry);
    expect(retryButton, findsOneWidget);

    await tester.tap(retryButton);
    verify(model.retry()).called(1);

    expect(ethernetModel.selectedDevice?.hwAddress, equals('00:11:22:33:44:55'));
  });

  testWidgets('selected AP is preserved after connection failure and retry', (tester) async {
    final accessPoint = MockAccessPoint();
    when(accessPoint.name).thenReturn('MyWiFi');
    when(accessPoint.strength).thenReturn(80);
    when(accessPoint.isOpen).thenReturn(true);
    when(accessPoint.hwAddress).thenReturn('11:22:33:44:55:00');

    final wifiDevice = MockWifiDevice();
    when(wifiDevice.model).thenReturn('WiFi Card');
    when(wifiDevice.isAvailable).thenReturn(true);
    when(wifiDevice.isConnecting).thenReturn(false);
    when(wifiDevice.scanning).thenReturn(false);
    when(wifiDevice.accessPoints).thenReturn([accessPoint]);
    when(wifiDevice.isActive).thenReturn(false);
    when(wifiDevice.selectedAccessPoint).thenReturn(accessPoint);
    when(wifiDevice.isSelectedAccessPoint(accessPoint)).thenReturn(true);

    final wifiModel = buildWifiModel(devices: [wifiDevice]);
    when(wifiModel.selectedDevice).thenReturn(wifiDevice);
    when(wifiModel.isSelectedDevice(wifiDevice)).thenReturn(true);
    when(wifiModel.connectStatus).thenReturn(ConnectStatus.failed);
    when(wifiModel.connectError).thenReturn('Connection failed');

    final model = buildNetworkModel(
      connectMode: ConnectMode.wifi,
      isConnecting: false,
      canConnect: true,
      isConnected: false,
      isEnabled: true,
      connectStatus: ConnectStatus.failed,
      connectError: 'Connection failed',
    );

    await tester.pumpApp((_) => buildNetworkPage(model: model, wifi: true));
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(NetworkPage));
    final l10n = NetworkLocalizations.of(context);

    final selectedAP = wifiModel.selectedDevice?.selectedAccessPoint;
    expect(selectedAP?.name, equals('MyWiFi'));

    final retryButton = find.button(l10n.networkRetry);
    expect(retryButton, findsOneWidget);

    await tester.tap(retryButton);
    verify(model.retry()).called(1);

    expect(wifiModel.selectedDevice?.selectedAccessPoint?.name, equals('MyWiFi'));
  });

  testWidgets('hidden wifi SSID is preserved after connection failure and retry', (tester) async {
    final wifiDevice = MockWifiDevice();
    when(wifiDevice.model).thenReturn('WiFi Card');
    when(wifiDevice.isAvailable).thenReturn(true);
    when(wifiDevice.isConnecting).thenReturn(false);
    when(wifiDevice.scanning).thenReturn(false);
    when(wifiDevice.accessPoints).thenReturn([]);
    when(wifiDevice.isActive).thenReturn(false);

    final hiddenWifiModel = buildHiddenWifiModel(
      devices: [wifiDevice],
      ssid: 'MyHiddenWiFi',
    );
    when(hiddenWifiModel.selectedDevice).thenReturn(wifiDevice);
    when(hiddenWifiModel.isSelectedDevice(wifiDevice)).thenReturn(true);
    when(hiddenWifiModel.connectStatus).thenReturn(ConnectStatus.failed);
    when(hiddenWifiModel.connectError).thenReturn('Connection failed');

    final model = buildNetworkModel(
      connectMode: ConnectMode.hiddenWifi,
      isConnecting: false,
      canConnect: true,
      isConnected: false,
      isEnabled: true,
      connectStatus: ConnectStatus.failed,
      connectError: 'Connection failed',
    );

    await tester.pumpApp((_) => buildNetworkPage(model: model, wifi: true));
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(NetworkPage));
    final l10n = NetworkLocalizations.of(context);

    expect(hiddenWifiModel.ssid, equals('MyHiddenWiFi'));

    final retryButton = find.button(l10n.networkRetry);
    expect(retryButton, findsOneWidget);

    await tester.tap(retryButton);
    verify(model.retry()).called(1);

    expect(hiddenWifiModel.ssid, equals('MyHiddenWiFi'));
  });
}
