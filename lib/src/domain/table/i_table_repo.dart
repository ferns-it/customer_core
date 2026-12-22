import 'package:customer_core/src/domain/table/models/table_reservation_settings_data.dart';
import 'package:customer_core/src/domain/checkout/models/payment_intent_details.dart';
import 'package:customer_core/src/infrastructure/core/failures/app_exceptions.dart';
import 'package:fpdart/fpdart.dart';

import 'models/reserve_dining_table.dart';
import 'models/table_reservation_details.dart';

abstract class ITableRepo {
  Future<Option> reserveDiningTable(ReserveDiningTable payload);

  Future<Either<AppExceptions, Map<String, dynamic>>> sendOtp(
    Map<String, dynamic> payload,
  );

  Future<Option> verifyEmailOtp(Map<String, dynamic> payload);

  Future<Either<AppExceptions, PaymentIntentDetails>> createPaymentIntent(
    Map<String, dynamic> payload,
  );

  Future<Either<AppExceptions, List<TableReservationDetails>>>
  reservationHistory();
  Future<Either<AppExceptions, TableReservationSettingsData>>
  getReservationSettings();
}
