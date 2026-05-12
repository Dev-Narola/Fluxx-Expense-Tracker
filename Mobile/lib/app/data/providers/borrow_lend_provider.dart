import 'package:dio/dio.dart';

import '../../../data/services/borrow_lend_api_service.dart';

class BorrowLendProvider extends BorrowLendApiService {
  BorrowLendProvider(Dio dio) : super(dio);
}
