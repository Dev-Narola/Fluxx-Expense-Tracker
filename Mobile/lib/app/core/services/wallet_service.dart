import 'package:get/get.dart';
import 'package:hive_ce/hive.dart';
import 'package:flux/app/core/services/hive_crypto.dart';

class WalletService extends GetxService {
  final activeWalletId = ''.obs;
  final isDefaultWalletView = false.obs;
  late Box _box;

  Future<WalletService> init() async {
    _box = await Hive.openBox('wallet_prefs', encryptionCipher: hiveCipher);
    final savedId = _box.get('active_wallet_id', defaultValue: '');
    if (savedId.isNotEmpty) {
      activeWalletId.value = savedId;
      isDefaultWalletView.value = true;
    }
    return this;
  }

  void setActiveWallet(String walletId) {
    activeWalletId.value = walletId;
    isDefaultWalletView.value = true;
    _persist(walletId);
  }

  void resetToAllWallets() {
    activeWalletId.value = '';
    isDefaultWalletView.value = false;
    _persist('');
  }

  Future<void> _persist(String walletId) async {
    await _box.put('active_wallet_id', walletId);
  }
}
