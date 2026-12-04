import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/formatter/id_formatter.dart';
import 'package:flutter_hbb/common/widgets/slide_to_confirm.dart';
import 'package:flutter_hbb/models/platform_model.dart';

final Set<String> _pendingPeers = {};

/// Match the peer configuration ID used by LoginConfigHandler::initialize.
String savedPasswordPeerId(String id) {
  final parts = id.replaceAll(' ', '').split('@');
  var peer = parts.first;
  if (peer.endsWith('/r') || peer.endsWith(r'\r')) {
    peer = peer.substring(0, peer.length - 2);
  }
  return parts.length > 1 ? '$peer@${parts[1].split('?').first}' : peer;
}

/// Asks the user to slide to confirm before a connection that would log in
/// with a saved password, so a stray click on a peer does not open a session.
/// Returns true to go on with the connection.
Future<bool> confirmConnectWithSavedPassword(String id,
    {String? password, String loginMethod = '', String? switchUuid}) async {
  if (switchUuid != null || loginMethod == 'request-approval') return true;
  final peerId = savedPasswordPeerId(id);
  // A second click while the dialog is open must not start another session.
  if (!_pendingPeers.add(peerId)) return false;
  try {
    if (!await _hasSavedPassword(peerId, password)) return true;
    return await _showSlideToConnect(peerId) == true;
  } catch (e) {
    debugPrint('Slide to connect failed, connecting without it: $e');
    return true;
  } finally {
    _pendingPeers.remove(peerId);
  }
}

Future<bool> _hasSavedPassword(String peerId, String? password) async {
  if (password != null && password.isNotEmpty) return true;
  if (await bind.mainPeerHasPassword(id: peerId)) return true;
  // Personal address book passwords are used when connecting by ID too.
  return bind.mainGetLocalOption(key: 'access_token').isNotEmpty &&
      gFFI.abModel.addressbooks.values.any((ab) =>
          ab.isPersonal() &&
          ab.peers.any((peer) => peer.id == peerId && peer.hash.isNotEmpty));
}

Future<bool?> _showSlideToConnect(String peerId) async {
  var alias = await bind.mainGetPeerOption(id: peerId, key: 'alias');
  if (alias.isEmpty) {
    for (final ab in gFFI.abModel.addressbooks.values) {
      for (final peer in ab.peers) {
        if (peer.id == peerId && alias.isEmpty) alias = peer.alias;
      }
    }
  }
  if (isDesktop) await windowOnTop(null);
  return gFFI.dialogManager.show<bool>(
    (setState, close, context) => CustomAlertDialog(
      title: Text(translate('Connect')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (alias.isNotEmpty)
            Text(alias, style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(formatID(peerId)),
          const SizedBox(height: 12),
          Text(translate('The password for this device is saved.')),
          const SizedBox(height: 16),
          SlideToConfirm(
            label: translate('Slide to connect'),
            onConfirmed: () => close(true),
          ),
        ],
      ),
      actions: [
        dialogButton('Cancel', onPressed: () => close(false), isOutline: true),
      ],
      onCancel: () => close(false),
    ),
    clickMaskDismiss: true,
    backDismiss: true,
  );
}
