import 'dart:developer';
import 'dart:math' show Random;

import 'package:customer_core/customer_core.dart';
import 'package:customer_core/src/domain/checkout/models/payment_intent_details.dart';
import 'package:customer_core/src/domain/table/models/table_reservation_settings_data.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:customer_core/src/application/core/api_response.dart';
import 'package:customer_core/src/application/core/base_controller.dart';
import 'package:customer_core/src/core/constants/app_identifiers.dart';
import 'package:customer_core/src/core/utils/alert_dialogs.dart';
import 'package:customer_core/src/domain/table/models/reserve_dining_table.dart';
import 'package:customer_core/src/domain/user/i_user_shared_prefs.dart';
import 'package:injectable/injectable.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:flutter/material.dart' as sdk show ThemeMode;

import '../../domain/table/i_table_repo.dart';
import '../../domain/table/models/table_reservation_details.dart';
import '../../infrastructure/core/end_points/end_points.dart';

@LazySingleton()
class TableProvider extends ChangeNotifier with BaseController {
  final ITableRepo _tableRepo;
  final IUserSharedPrefsRepo _userSharedPrefsRepo;

  final List<TableReservationDetails> _tableReservations = [];

  TableProvider({
    required ITableRepo tableRepo,
    required IUserSharedPrefsRepo userSharedPrefsRepo,
  }) : _tableRepo = tableRepo,
       _userSharedPrefsRepo = userSharedPrefsRepo;

  List<TableReservationDetails> get tableReservations => _tableReservations;

  APIResponse<List<TableReservationDetails>> _tableReservationsResponse =
      APIResponse<List<TableReservationDetails>>.initial();

  APIResponse<List<TableReservationDetails>> get tableRespo =>
      _tableReservationsResponse;

  // bool get isEmpty => _ordersResponse.data?.isEmpty ?? true;

  bool get isEmpty => _tableReservationsResponse.data?.isEmpty ?? true;

  final reservationFormKey = GlobalKey<FormBuilderState>();

  int _totalChair = 1;

  int get totalChair => _totalChair;

  DateTime _reservationDate = DateTime.now();

  DateTime get reservationDate => _reservationDate;

  bool _isReservingTable = false;

  bool get isReservingTable => _isReservingTable;

  bool _isReservingTableHistory = false;

  bool get isReservingTableHistory => _isReservingTableHistory;

  // OTP / payment state
  bool _isSendingOtp = false;
  bool _isVerifyingOtp = false;
  bool _isCreatingPaymentIntent = false;
  bool _isConfirmingReservation = false;
  bool _otpPending = false;
  bool _needsAdvancePayment = false;
  String _otpEmail = '';
  String? _otpToken;
  PaymentIntentDetails? _reservationPaymentIntent;
  String? _paidReservationTransactionId;
  String? _paidReservationFingerprint;

  bool get isSendingOtp => _isSendingOtp;
  bool get isVerifyingOtp => _isVerifyingOtp;
  bool get isCreatingPaymentIntent => _isCreatingPaymentIntent;
  bool get isConfirmingReservation => _isConfirmingReservation;
  bool get otpPending => _otpPending;
  bool get needsAdvancePayment => _needsAdvancePayment;
  String get otpEmail => _otpEmail;
  PaymentIntentDetails? get reservationPaymentIntent =>
      _reservationPaymentIntent;

  late TabController tabController;
  TableReservationSettingsData? _settings;
  bool _isReservationSettingsLoaded = false;
  bool _isReservationSettingsLoading = false;
  bool _hasAttemptedReservationSettings = false;

  TableReservationSettingsData? get settings => _settings;
  bool get isReservationSettingsLoaded => _isReservationSettingsLoaded;
  bool get isReservationSettingsLoading => _isReservationSettingsLoading;
  bool get hasAttemptedReservationSettings => _hasAttemptedReservationSettings;
  bool get isReservationEnabled => _settings?.isEnabled ?? false;

  int get maxPartySize => _settings?.settings.maxPartySizeInt ?? 50;
  SettingsData? get reservationSettings => _settings?.settings;
  String get advanceType =>
      _settings?.settings.advanceType?.trim().toLowerCase() ?? 'total';
  int get minAdvanceChairs => _settings?.settings.minChairsInt ?? 0;
  bool get requiresChairMinimum => advanceType.contains('chair');
  bool get requiresAdvance {
    final r = _settings?.settings;
    if (r == null || !r.hasAdvance) return false;
    return !requiresChairMinimum || _totalChair >= r.minChairsInt;
  }

  double get advanceAmount {
    final r = _settings?.settings;
    if (r == null || !r.hasAdvance) return 0;
    if (!requiresChairMinimum) return r.advanceAmountValue;
    if (!requiresAdvance) return 0;

    final minimumAmount = r.minAdvanceValue > 0
        ? r.minAdvanceValue
        : _parseFormattedAmount(r.minAdvanceFormatted);
    return minimumAmount * _totalChair;
  }

  double _parseFormattedAmount(String? value) {
    if (value == null || value.trim().isEmpty) return 0;
    final numericValue = value
        .replaceAll(',', '')
        .replaceAll(RegExp(r'[^0-9.-]'), '');
    return double.tryParse(numericValue) ?? 0;
  }

  void incrementTotalChairs() {
    if (_totalChair >= maxPartySize) return;
    _totalChair += 1;
    notifyListeners();
  }

  void decrementTotalChairs() {
    if (_totalChair == 1) return;
    _totalChair -= 1;
    notifyListeners();
  }

  void onChangeReservationDate(DateTime date) {
    _reservationDate = date;
    notifyListeners();
  }

  Future<bool> _startReservation({required TimeOfDay reservationTime}) async {
    final settingsData = _settings?.settings;
    if (settingsData == null) {
      AlertDialogs.showError(
        'Reservation settings are not available. Please try again.',
      );
      return false;
    }
    if (reservationFormKey.currentState?.saveAndValidate() != true) {
      return false;
    }

    _needsAdvancePayment = false;
    _otpPending = false;

    // Case 2: advance payment
    if (settingsData.hasAdvance && requiresAdvance) {
      _needsAdvancePayment = true;
      notifyListeners();
      return false;
    }

    // Case 1a: no OTP
    final otpVerify = settingsData.otpVerify?.trim().toLowerCase() == 'active';
    if (!otpVerify) {
      return _createReservation(reservationTime: reservationTime);
    }

    // Case 1b: OTP
    final values = reservationFormKey.currentState!.value;
    _otpEmail = values['email'] as String? ?? '';

    final sent = await sendOtp(
      email: _otpEmail,
      customerName: values['name'] as String? ?? '',
      phone: values['phone'] as String? ?? '',
    );

    // Set only after sending, so the screen opens the OTP dialog on success.
    _otpPending = sent;
    notifyListeners();
    return false;
  }

  Future<bool> reserveADiningTable({required TimeOfDay reservationTime}) async {
    if (_isReservingTable) return false;
    _isReservingTable = true;
    notifyListeners();
    try {
      return await _startReservation(reservationTime: reservationTime);
    } finally {
      _isReservingTable = false;
      notifyListeners();
    }
  }
  // Future<bool> reserveADiningTable({required TimeOfDay reservationTime}) async {
  //   final settingsData = _settings?.settings;
  //   if (settingsData == null) {
  //     AlertDialogs.showError(
  //       'Reservation settings are not available. Please try again.',
  //     );
  //     return false;
  //   }
  //   if (reservationFormKey.currentState?.saveAndValidate() != true) {
  //     return false;
  //   }

  //   final haveAdvance = settingsData.hasAdvance;
  //   final otpVerify = settingsData.otpVerify?.trim().toLowerCase() == 'yes';

  //   _needsAdvancePayment = false;
  //   _otpPending = false;

  //   if (haveAdvance && requiresAdvance) {
  //     _needsAdvancePayment = true;
  //     notifyListeners();
  //     return false;
  //   }

  //   // Case 1: No advance payment
  //   if (otpVerify) {
  //     // Sub-case 1b: OTP verification required
  //     _otpPending = true;
  //     notifyListeners();

  //     final loggedUser = await _userSharedPrefsRepo.getUserData();
  //     final formEmail =
  //         reservationFormKey.currentState?.value['email'] as String?;
  //     final email = formEmail?.isNotEmpty == true
  //         ? formEmail
  //         : loggedUser?.user.userEmail;
  //     _otpEmail = email ?? '';

  //     if (_otpEmail.isEmpty) {
  //       AlertDialogs.showInfo('Please enter your email address');
  //       _otpPending = false;
  //       notifyListeners();
  //       return false;
  //     }

  //     final values = reservationFormKey.currentState!.value;
  //     final sent = await sendOtp(
  //       email: _otpEmail,
  //       customerName: values['name'] as String? ?? '',
  //       phone: values['phone'] as String? ?? '',
  //     );
  //     if (!sent) {
  //       _otpPending = false;
  //       notifyListeners();
  //       return false;
  //     }

  //     // UI will show OTP input; user must call verifyOtpAndReserve next
  //     return false;
  //   }

  //   // Sub-case 1a: No OTP required -> create reservation directly
  //   return await _createReservation(reservationTime: reservationTime);
  // }

  Future<bool> sendOtp({
    required String email,
    required String customerName,
    required String phone,
  }) async {
    _isSendingOtp = true;
    _otpToken = null;
    notifyListeners();

    try {
      final otp = (100000 + Random.secure().nextInt(900000)).toString();
      final response = await _tableRepo.sendOtp({
        'shopID': AppIdentifiers.kShopId,
        'email': email,
        'otp': otp,
        'customerName': customerName,
        'phone': phone,
      });

      return response.match(
        (error) {
          AlertDialogs.showError(error.message);
          return false;
        },
        (data) {
          _otpToken = data['otpToken']?.toString(); // null with the current API
          AlertDialogs.showSuccess('OTP sent to $email');
          return true;
        },
      );
    } finally {
      _isSendingOtp = false;
      notifyListeners();
    }
  }

  /// Verify the OTP entered by the user and then create the reservation.
  Future<bool> verifyOtpAndReserve({
    required String otp,
    required TimeOfDay reservationTime,
  }) async {
    if (_otpEmail.isEmpty) {
      AlertDialogs.showError('No email found for OTP verification');
      return false;
    }

    _isVerifyingOtp = true;
    notifyListeners();

    try {
      final loggedUser = await _userSharedPrefsRepo.getUserData();
      final response = await _tableRepo.verifyEmailOtp({
        'secretkey': KeyConfig.instance.fpSecretKey,
        'shopID': AppIdentifiers.kShopId,
        'email': _otpEmail,
        'otp': otp,
        'purpose': 'email_verification',
        'otpToken': _otpToken ?? '',
        'userID': loggedUser?.user.userID ?? '',
        'userType': loggedUser == null ? 'Guest' : 'Registered',
      });

      final verified = response.fold(
        () {
          AlertDialogs.showSuccess('OTP verified successfully');
          return true;
        },
        (error) {
          AlertDialogs.showError(error.message);
          return false;
        },
      );

      if (!verified) return false;

      _otpPending = false;
      _otpEmail = '';
      _otpToken = null;
      return await _createReservation(reservationTime: reservationTime);
    } finally {
      _isVerifyingOtp = false;
      notifyListeners();
    }
  }

  void cancelOtpVerification() {
    _otpPending = false;
    _otpEmail = '';
    _otpToken = null;
    notifyListeners();
  }

  /// Create a payment intent for advance payment (Case 2).
  Future<bool> createPaymentIntent({
    required double amount,
    required String currency,
  }) async {
    _isCreatingPaymentIntent = true;
    notifyListeners();

    try {
      final loggedUser = await _userSharedPrefsRepo.getUserData();
      final userID = loggedUser?.user.userID ?? '';

      final response = await _tableRepo.createPaymentIntent({
        'userID': userID,
        'shopID': AppIdentifiers.kShopId,
        'amount': amount.toStringAsFixed(
          AppConfig.instance.country.decimalPlaces,
        ),
        'currency': currency.toUpperCase(),
      });

      return response.match(
        (error) {
          AlertDialogs.showError(error.message);
          return false;
        },
        (details) {
          _reservationPaymentIntent = details;
          final hasStripeCredentials =
              details.paymentIntent?.client_secret?.isNotEmpty == true &&
              details.paymentIntent?.id?.isNotEmpty == true;
          if (!hasStripeCredentials) {
            AlertDialogs.showError(
              'Payment setup did not return valid Stripe details.',
            );
          }
          return hasStripeCredentials;
        },
      );
    } finally {
      _isCreatingPaymentIntent = false;
      notifyListeners();
    }
  }

  /// Confirm the reservation after successful payment (Case 2).
  Future<bool> confirmReservationWithPayment({
    required TimeOfDay reservationTime,
    required String transactionId,
    required String paymentMethod,
  }) async {
    _isConfirmingReservation = true;
    notifyListeners();

    try {
      final loggedUser = await _userSharedPrefsRepo.getUserData();
      final email = loggedUser?.user.userEmail;
      final userID = loggedUser?.user.userID ?? '';

      if (reservationFormKey.currentState?.saveAndValidate() != true) {
        return false;
      }
      final values = reservationFormKey.currentState?.value;

      if (values == null || values.isEmpty) {
        return false;
      }

      final reservationEmail = (values['email'] as String?) ?? email;
      if (reservationEmail == null || reservationEmail.isEmpty) {
        AlertDialogs.showInfo('Please enter your email address');
        return false;
      }

      final reservationDateTime = DateTime(
        _reservationDate.year,
        _reservationDate.month,
        _reservationDate.day,
        reservationTime.hour,
        reservationTime.minute,
      );

      final advanceAmountValue = advanceAmount.toStringAsFixed(
        AppConfig.instance.country.decimalPlaces,
      );

      final payload = ReserveDiningTable(
        userID: userID,
        advanceAmount: advanceAmountValue,
        totalChair: totalChair,
        reservationDateTime: reservationDateTime,
        source: 'Flutter',
        message: values['message'] ?? '',
        transactionId: transactionId,
        baseUrl: Endpoints.kTableReservationBaseUrl,
        phone: values['phone'] ?? '',
        advancePayment: 'Yes',
        name: values['name'] ?? '',
        paymentMethod: paymentMethod,
        shopId: AppIdentifiers.kShopId,
        email: reservationEmail,
      );

      final response = await _tableRepo.reserveDiningTable(payload);
      return response.fold(
        () {
          AlertDialogs.showSuccess('Reservation Booked Successfully');
          return true;
        },
        (error) {
          AlertDialogs.showError(error.message);
          return false;
        },
      );
    } finally {
      _isConfirmingReservation = false;
      notifyListeners();
    }
  }

  /// Collects the advance payment with Stripe and books only after it succeeds.
  Future<bool> payAdvanceAndReserve({
    required TimeOfDay reservationTime,
  }) async {
    final values = reservationFormKey.currentState?.value ?? const {};
    final amount = advanceAmount;
    if (amount <= 0) {
      AlertDialogs.showError('The advance payment amount is invalid.');
      return false;
    }

    final fingerprint = [
      _reservationDate.toIso8601String(),
      reservationTime.hour,
      reservationTime.minute,
      _totalChair,
      amount,
      values['name'],
      values['email'],
      values['phone'],
      values['message'],
    ].join('|');
    final previousTransactionId = _paidReservationFingerprint == fingerprint
        ? _paidReservationTransactionId
        : null;
    if (previousTransactionId != null) {
      final reserved = await confirmReservationWithPayment(
        reservationTime: reservationTime,
        transactionId: previousTransactionId,
        paymentMethod: 'Stripe',
      );
      if (reserved) {
        _paidReservationTransactionId = null;
        _paidReservationFingerprint = null;
      }
      return reserved;
    }

    if (Stripe.publishableKey.isEmpty) {
      AlertDialogs.showError('Stripe is not configured for this store.');
      return false;
    }

    final created = await createPaymentIntent(
      amount: amount,
      currency: AppConfig.instance.country.currencyCode,
    );
    if (!created) return false;

    final intent = _reservationPaymentIntent?.paymentIntent;
    final clientSecret = intent?.client_secret;
    final transactionId = intent?.id;
    if (clientSecret == null ||
        clientSecret.isEmpty ||
        transactionId == null ||
        transactionId.isEmpty) {
      AlertDialogs.showError('Could not start the payment. Please try again.');
      return false;
    }

    try {
      await Stripe.instance.initPaymentSheet(
        paymentSheetParameters: SetupPaymentSheetParameters(
          style: sdk.ThemeMode.light,
          paymentIntentClientSecret: clientSecret,
          merchantDisplayName: AppConfig.instance.applicationName,
        ),
      );
      await Stripe.instance.presentPaymentSheet();
    } on StripeException catch (error) {
      if (error.error.code != FailureCode.Canceled) {
        AlertDialogs.showError(
          error.error.localizedMessage ?? 'Payment failed.',
        );
      }
      return false;
    } catch (_) {
      AlertDialogs.showError('Payment failed. Please try again.');
      return false;
    }

    _paidReservationTransactionId = transactionId;
    _paidReservationFingerprint = fingerprint;
    final reserved = await confirmReservationWithPayment(
      reservationTime: reservationTime,
      transactionId: transactionId,
      paymentMethod: 'Stripe',
    );
    if (reserved) {
      _paidReservationTransactionId = null;
      _paidReservationFingerprint = null;
    }
    return reserved;
  }

  /// Low-level reservation creation (no advance, no OTP).
  Future<bool> _createReservation({required TimeOfDay reservationTime}) async {
    final loggedUser = await _userSharedPrefsRepo.getUserData();
    final email = loggedUser?.user.userEmail;
    final userID = loggedUser?.user.userID ?? '';

    log(userID, name: 'userID');

    if (reservationFormKey.currentState?.saveAndValidate() != true) {
      return false;
    }

    final values = reservationFormKey.currentState?.value;

    if (values == null || values.isEmpty) {
      return false;
    }

    final reservationEmail = (values['email'] as String?) ?? email;
    if (reservationEmail == null || reservationEmail.isEmpty) {
      AlertDialogs.showInfo('Please enter your email address');
      return false;
    }

    final reservationDateTime = DateTime(
      _reservationDate.year,
      _reservationDate.month,
      _reservationDate.day,
      reservationTime.hour,
      reservationTime.minute,
    );

    final payload = ReserveDiningTable(
      userID: userID,
      advanceAmount: '0',
      totalChair: totalChair,
      reservationDateTime: reservationDateTime,
      source: 'Flutter',
      message: values['message'] ?? '',
      transactionId: '',
      baseUrl: Endpoints.kTableReservationBaseUrl,
      phone: values['phone'] ?? '',
      advancePayment: 'No',
      name: values['name'] ?? '',
      paymentMethod: '',
      shopId: AppIdentifiers.kShopId,
      email: reservationEmail,
    );

    final response = await _tableRepo.reserveDiningTable(payload);
    return response.fold(
      () {
        AlertDialogs.showSuccess('Reservation Booked Successfully');
        return true;
      },
      (error) {
        AlertDialogs.showError(error.message);
        return false;
      },
    );
  }

  @override
  Future<void> init() {
    fetchAllTableReservations();
    _isReservingTableHistory = true;
    return super.init();
  }

  void setTotalChair(int value) {
    final v = value.clamp(1, maxPartySize).toInt();
    if (v == _totalChair) return;
    _totalChair = v;
    notifyListeners();
  }

  Future<void> fetchAllTableReservations() async {
    try {
      _tableReservationsResponse = APIResponse.loading();
      _tableReservations.clear();
      notifyListeners();
      final response = await _tableRepo.reservationHistory();
      response.fold(
        (exception) {
          _tableReservationsResponse = throwAppException(exception);
          notifyListeners();
        },
        (reservations) {
          // _tableReservations.clear();
          _tableReservationsResponse = APIResponse.completed(reservations);
          notifyListeners();
        },
      );
    } finally {
      _isReservingTableHistory = false;
      notifyListeners();
    }
  }

  Future<void> fetchReservationSettings() async {
    if (_isReservationSettingsLoaded ||
        _isReservationSettingsLoading ||
        _hasAttemptedReservationSettings) {
      return;
    }

    _isReservationSettingsLoading = true;
    _hasAttemptedReservationSettings = true;
    notifyListeners();

    try {
      final response = await _tableRepo.getReservationSettings();

      response.fold(
        (error) {
          _settings = null;
          log(
            'Failed to fetch reservation settings: ${error.message}',
            name: 'ReservationSettings',
          );
        },
        (s) {
          _settings = s;

          log('Reservation enabled: ${s.isEnabled}');
          log('Max party size: ${s.settings.maxPartySizeInt}');

          final max = s.settings.maxPartySizeInt;
          if (_totalChair > max) {
            _totalChair = max;
          }
        },
      );
    } catch (e, stackTrace) {
      _settings = null;
      log('Reservation settings exception: $e', stackTrace: stackTrace);
    } finally {
      _isReservationSettingsLoaded = _settings != null;
      _isReservationSettingsLoading = false;
      notifyListeners();
    }
  }

  Future<void> retryReservationSettings() async {
    if (_isReservationSettingsLoading) return;
    _hasAttemptedReservationSettings = false;
    await fetchReservationSettings();
  }

  void clearValues() {
    reservationFormKey.currentState?.reset();
    _totalChair = 1;
    _reservationDate = DateTime.now();
    _paidReservationTransactionId = null;
    _paidReservationFingerprint = null;
    notifyListeners();
  }
}
