import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ubuntu_localizations/ubuntu_localizations.dart';
import 'package:ubuntu_provision/src/network/connect_model.dart';
import 'package:ubuntu_provision/src/network/connect_view.dart';
import 'package:ubuntu_provision/src/network/ethernet_view.dart';
import 'package:ubuntu_provision/src/network/hidden_wifi_view.dart';
import 'package:ubuntu_provision/src/network/wifi_view.dart';
import 'package:ubuntu_provision/ubuntu_provision.dart';
import 'package:ubuntu_wizard/ubuntu_wizard.dart';
import 'package:yaru/constants.dart';
import 'package:yaru/yaru.dart';

export 'connect_model.dart' show ConnectMode;

/// https://github.com/canonical/ubuntu-desktop-installer/issues/30
class NetworkPage extends ConsumerWidget with ProvisioningPage {
  NetworkPage({super.key});

  @override
  Future<bool> load(BuildContext context, WidgetRef ref) {
    final model = ref.read(networkModelProvider);
    model.addConnectMode(ref.read(ethernetModelProvider));
    model.addConnectMode(ref.read(wifiModelProvider));
    model.addConnectMode(ref.read(hiddenWifiModelProvider));
    model.addConnectMode(ref.read(noConnectModelProvider));
    return model
        .init()
        .then((_) => model.selectConnectMode())
        .then((_) => true);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final model = ref.watch(networkModelProvider);
    final lang = NetworkLocalizations.of(context);

    final Widget button;
    if (model.isEnabled && model.canConnect) {
      button = _ConnectButton(model: model);
    } else {
      button = NextWizardButton(
        enabled: model.isEnabled && !model.isConnecting && model.isConnected,
        onNext: model.cleanup,
        onReturn: model.init,
        focusNode: ref.watch(_nextFocusNodeProvider),
      );
    }

    return HorizontalPage(
      windowTitle: lang.networkPageTitle,
      title: lang.networkPageHeader,
      padding: const EdgeInsets.all(kYaruPagePadding),
      bottomBar: WizardBar(
        leading: const BackWizardButton(),
        trailing: [button],
      ),
      children: <Widget>[
        Text(lang.networkPageBody),
        const SizedBox(height: kWizardSpacing),
        _ConnectionStatusIndicator(model: model),
        if (model.connectError != null) ...[
          const SizedBox(height: kWizardSpacing),
          _ConnectionErrorIndicator(model: model),
        ],
        const SizedBox(height: kWizardSpacing),
        const Divider(),
        const SizedBox(height: kWizardSpacing),
        EthernetRadioButton(
          value: model.connectMode,
          onChanged: (_) {
            model.clearError();
            model.selectConnectMode(ConnectMode.ethernet);
          },
        ),
        EthernetView(
          expanded: model.connectMode == ConnectMode.ethernet,
          onEnabled: () {
            model.clearError();
            model.selectConnectMode(ConnectMode.ethernet);
          },
        ),
        WifiRadioButton(
          value: model.connectMode,
          onChanged: (_) {
            model.clearError();
            model.selectConnectMode(ConnectMode.wifi);
          },
        ),
        WifiView(
          expanded: model.connectMode == ConnectMode.wifi,
          onEnabled: () {
            model.clearError();
            model.selectConnectMode(ConnectMode.wifi);
          },
          onSelected: (_, __) {
            model.clearError();
            model.selectConnectMode(ConnectMode.wifi);
          },
          tabFocusNode: ref.watch(_nextFocusNodeProvider),
        ),
        HiddenWifiRadioButton(
          value: model.connectMode,
          onChanged: (_) {
            model.clearError();
            model.selectConnectMode(ConnectMode.hiddenWifi);
          },
        ),
        HiddenWifiView(
          expanded: model.connectMode == ConnectMode.hiddenWifi,
        ),
        NoConnectView(
          value: model.connectMode,
          onChanged: (_) {
            model.clearError();
            model.selectConnectMode(ConnectMode.none);
          },
        ),
      ],
    );
  }
}

class _ConnectButton extends ConsumerWidget {
  const _ConnectButton({required this.model});

  final NetworkModel model;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = NetworkLocalizations.of(context);

    if (model.connectStatus == ConnectStatus.failed) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          OutlinedButton(
            onPressed: model.clearError,
            child: Text(lang.networkCancel),
          ),
          const SizedBox(width: kWizardSpacing),
          FilledButton(
            onPressed: model.retry,
            child: Text(lang.networkRetry),
          ),
        ],
      );
    }

    return WizardButton(
      label: model.isConnecting ? lang.networkConnecting : lang.networkConnect,
      enabled: !model.isConnecting,
      onActivated: model.connect,
    );
  }
}

class _ConnectionStatusIndicator extends ConsumerWidget {
  const _ConnectionStatusIndicator({required this.model});

  final NetworkModel model;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = NetworkLocalizations.of(context);
    final theme = Theme.of(context);

    switch (model.connectStatus) {
      case ConnectStatus.connecting:
        return _StatusRow(
          icon: const YaruCircularProgressIndicator(strokeWidth: 3),
          text: lang.networkConnecting,
          textStyle: theme.textTheme.bodyMedium,
        );
      case ConnectStatus.connected:
        return _StatusRow(
          icon: Icon(YaruIcons.ok_simple, color: theme.colorScheme.primary),
          text: lang.networkConnected,
          textStyle: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.bold,
          ),
        );
      case ConnectStatus.failed:
        return _StatusRow(
          icon: Icon(YaruIcons.error, color: theme.colorScheme.error),
          text: lang.networkConnectionFailed,
          textStyle: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.error,
          ),
        );
      case ConnectStatus.idle:
      default:
        return const SizedBox.shrink();
    }
  }
}

class _ConnectionErrorIndicator extends ConsumerWidget {
  const _ConnectionErrorIndicator({required this.model});

  final NetworkModel model;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    return YaruInfoBox(
      yaruInfoType: YaruInfoType.error,
      title: Text(model.connectError ?? ''),
      padding: const EdgeInsets.all(kYaruPagePadding / 2),
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({
    required this.icon,
    required this.text,
    this.textStyle,
  });

  final Widget icon;
  final String text;
  final TextStyle? textStyle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox.square(dimension: 24, child: icon),
        const SizedBox(width: 8),
        Text(text, style: textStyle),
      ],
    );
  }
}

final _nextFocusNodeProvider = ProvisioningPage.createNextFocusNodeProvider();
