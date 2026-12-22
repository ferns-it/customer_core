import 'dart:convert';

import 'package:customer_core/customer_core.dart';
import 'package:customer_core/src/domain/table/models/table_reservation_settings_data.dart';
import 'package:customer_core/src/domain/checkout/models/payment_intent_details.dart';
import 'package:dio/dio.dart';
import 'package:customer_core/src/core/constants/app_identifiers.dart';
import 'package:customer_core/src/domain/table/i_table_repo.dart';
import 'package:customer_core/src/domain/table/models/reserve_dining_table.dart';
import 'package:customer_core/src/domain/table/models/table_reservation_details.dart';
import 'package:customer_core/src/infrastructure/core/failures/app_exceptions.dart';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';

import '../core/api_manager/api_manager.dart';
import '../core/end_points/end_points.dart';

@LazySingleton(as: ITableRepo)
class TableRepo implements ITableRepo {
  @override
  Future<Either<AppExceptions, List<TableReservationDetails>>>
  reservationHistory() async {
    try {
      final response = await APIManager.get(
        api: Endpoints.kDiningTableReservationHistory,
        needAuth: true,
        params: "${AppIdentifiers.kShopId}/all",
      );
      if (response == null) return Left(InternalServerErrorException());
      final rawData = jsonDecode(response);
      final data = rawData["enquiryList"] as List;
      return right(
        data.map((e) => TableReservationDetails.fromJson(e)).toList(),
      );
    } on DioException catch (e) {
      return Left(
        e.error is AppExceptions
            ? e.error as AppExceptions
            : InternalServerErrorException(),
      );
    } catch (_) {
      return Left(InternalServerErrorException());
    }
  }

  @override
  Future<Either<AppExceptions, TableReservationSettingsData>>
  getReservationSettings() async {
    try {
      final response = await APIManager.get(
        api: Endpoints.kDiningTableReservationSettings,
        needAuth: true,
        params: AppIdentifiers.kShopId,
        additionalHeaders: {
          "x-secretkey": KeyConfig.instance.reservationSecretKey,
        },
      );

      if (response == null) {
        return Left(InternalServerErrorException());
      }

      final rawData = jsonDecode(response) as Map<String, dynamic>;

      if (rawData['error'] == true) {
        return Left(InternalServerErrorException());
      }

      // API returns the data directly, not inside a "data" object.
      return Right(TableReservationSettingsData.fromMap(rawData));
    } on DioException catch (e) {
      return Left(
        e.error is AppExceptions
            ? e.error as AppExceptions
            : InternalServerErrorException(),
      );
    } catch (e, stackTrace) {
      print('Reservation settings parsing error: $e');
      print(stackTrace);
      return Left(InternalServerErrorException());
    }
  }

  @override
  Future<Option> reserveDiningTable(ReserveDiningTable payload) async {
    try {
      final response = await APIManager.post(
        api: Endpoints.kDiningTableReservationNew,
        data: payload.toJson(),
        additionalHeaders: {
          "x-secretkey": KeyConfig.instance.reservationSecretKey,
        },
      );
      if (response == null) return Option.of(InternalServerErrorException());
      return const Option.none();
    } on DioException catch (e) {
      return Option.of(
        e.error is AppExceptions
            ? e.error as AppExceptions
            : InternalServerErrorException(),
      );
    } catch (_) {
      return Option.of(InternalServerErrorException());
    }
  }

  @override
  Future<Either<AppExceptions, Map<String, dynamic>>> sendOtp(
    Map<String, dynamic> payload,
  ) async {
    try {
      final response = await APIManager.post(
        api: Endpoints.kDiningTableReservationSendOtp,
        data: payload,
        dataKeyChecking: false,
        additionalHeaders: {
          "x-secretkey": KeyConfig.instance.reservationSecretKey,
        },
      );
      if (response == null) return Left(InternalServerErrorException());
      final decoded = jsonDecode(response) as Map<String, dynamic>;
      if (decoded['error'] == true) {
        return Left(InternalServerErrorException());
      }
      final data = decoded['data'];
      return Right(data is Map<String, dynamic> ? data : decoded);
    } on DioException catch (e) {
      return Left(
        e.error is AppExceptions
            ? e.error as AppExceptions
            : InternalServerErrorException(),
      );
    } catch (_) {
      return Left(InternalServerErrorException());
    }
  }

  @override
  Future<Option> verifyEmailOtp(Map<String, dynamic> payload) async {
    try {
      final response = await APIManager.post(
        api: Endpoints.kVerifyEmailOTP,
        data: payload,
        dataKeyChecking: false,
      );
      if (response == null) return Option.of(InternalServerErrorException());
      final decoded = jsonDecode(response) as Map<String, dynamic>;
      if (decoded['error'] == true) {
        return Option.of(InternalServerErrorException());
      }
      return const Option.none();
    } on DioException catch (e) {
      return Option.of(
        e.error is AppExceptions
            ? e.error as AppExceptions
            : InternalServerErrorException(),
      );
    } catch (_) {
      return Option.of(InternalServerErrorException());
    }
  }

  @override
  Future<Either<AppExceptions, PaymentIntentDetails>> createPaymentIntent(
    Map<String, dynamic> payload,
  ) async {
    try {
      final response = await APIManager.post(
        api: Endpoints.kDiningTableReservationCreatePaymentIntent,
        data: payload,
        needAuth: true,
        additionalHeaders: {
          "x-secretkey": KeyConfig.instance.reservationSecretKey,
        },
      );
      if (response == null) return Left(InternalServerErrorException());
      final decoded = jsonDecode(response) as Map<String, dynamic>;
      final data = decoded['data'] is Map<String, dynamic>
          ? decoded['data'] as Map<String, dynamic>
          : decoded;
      if (decoded['error'] == true) {
        return Left(InternalServerErrorException());
      }
      return Right(PaymentIntentDetails.fromMap(data));
    } on DioException catch (e) {
      return Left(
        e.error is AppExceptions
            ? e.error as AppExceptions
            : InternalServerErrorException(),
      );
    } catch (_) {
      return Left(InternalServerErrorException());
    }
  }
}
