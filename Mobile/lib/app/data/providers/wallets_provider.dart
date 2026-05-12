import 'package:dio/dio.dart';

import '../../../data/services/wallet_api_service.dart';

class WalletsProvider extends WalletApiService {
  WalletsProvider(Dio dio) : super(dio);
}
