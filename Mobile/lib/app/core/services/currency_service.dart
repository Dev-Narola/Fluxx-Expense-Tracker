import 'package:get/get.dart';
import 'package:hive_ce/hive.dart';
import 'package:flux/app/core/services/settings_service.dart';

class CurrencyService extends GetxService {
  static CurrencyService get to => Get.find();

  final _box = Hive.box('settings');
  final _currencyKey = 'selected_currency_symbol';
  final _currencyCodeKey = 'selected_currency_code';

  final currencySymbol = '${Get.find<SettingsService>().symbol}'.obs;
  final currencyCode = 'INR'.obs;

  String get symbol => currencySymbol.value;
  String get code => currencyCode.value;

  @override
  void onInit() {
    super.onInit();
    _loadCurrency();
  }

  void _loadCurrency() {
    currencySymbol.value = _box.get(_currencyKey, defaultValue: '${Get.find<SettingsService>().symbol}');
    currencyCode.value = _box.get(_currencyCodeKey, defaultValue: 'INR');
  }

  Future<void> setCurrency(String newSymbol, String newCode) async {
    currencySymbol.value = newSymbol;
    currencyCode.value = newCode;
    await _box.put(_currencyKey, newSymbol);
    await _box.put(_currencyCodeKey, newCode);
  }
}
