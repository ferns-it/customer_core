// ignore_for_file: public_member_api_docs, sort_constructors_first
import 'dart:convert';

String? _stringValue(dynamic value) => value?.toString();

class TableReservationSettingsData {
  final SellerData seller;
  final String? reservation;
  final SettingsData settings;
  TableReservationSettingsData({
    required this.seller,
    this.reservation,
    required this.settings,
  });

  TableReservationSettingsData copyWith({
    SellerData? seller,
    String? reservation,
    SettingsData? settings,
  }) {
    return TableReservationSettingsData(
      seller: seller ?? this.seller,
      reservation: reservation ?? this.reservation,
      settings: settings ?? this.settings,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'seller': seller.toMap(),
      'reservation': reservation,
      'settings': settings.toMap(),
    };
  }

  factory TableReservationSettingsData.fromMap(Map<String, dynamic> map) {
    return TableReservationSettingsData(
      seller: SellerData.fromMap(map['seller'] as Map<String, dynamic>),
      reservation: _stringValue(map['reservation']),
      settings: SettingsData.fromMap(map['settings'] as Map<String, dynamic>),
    );
  }

  String toJson() => json.encode(toMap());

  factory TableReservationSettingsData.fromJson(String source) =>
      TableReservationSettingsData.fromMap(
        json.decode(source) as Map<String, dynamic>,
      );

  @override
  String toString() =>
      'TableReservationSettingsData(seller: $seller, reservation: $reservation, settings: $settings)';

  @override
  bool operator ==(covariant TableReservationSettingsData other) {
    if (identical(this, other)) return true;

    return other.seller == seller &&
        other.reservation == reservation &&
        other.settings == settings;
  }

  @override
  int get hashCode =>
      seller.hashCode ^ reservation.hashCode ^ settings.hashCode;
  bool get isEnabled => reservation?.toLowerCase() == 'enabled';
}

class SellerData {
  final String? id;
  final String? name;
  final String? email;
  SellerData({this.id, this.name, this.email});

  SellerData copyWith({String? id, String? name, String? email}) {
    return SellerData(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{'id': id, 'name': name, 'email': email};
  }

  factory SellerData.fromMap(Map<String, dynamic> map) {
    return SellerData(
      id: _stringValue(map['id']),
      name: _stringValue(map['name']),
      email: _stringValue(map['email']),
    );
  }

  String toJson() => json.encode(toMap());

  factory SellerData.fromJson(String source) =>
      SellerData.fromMap(json.decode(source) as Map<String, dynamic>);

  @override
  String toString() => 'SellerData(id: $id, name: $name, email: $email)';

  @override
  bool operator ==(covariant SellerData other) {
    if (identical(this, other)) return true;

    return other.id == id && other.name == name && other.email == email;
  }

  @override
  int get hashCode => id.hashCode ^ name.hashCode ^ email.hashCode;
}

class SettingsData {
  final String? earlyBooking;
  final String? lateBooking;
  final String? lateCancel;
  final String? timeinterval;
  final String? maxPartySize;
  final String? haveAdvance;
  final String? advanceAmount;
  final String? advanceType;
  final String? minChairs;
  final String? minAdvance;
  final String? otpVerify;
  final String? viewType;
  final String? advanceAmountFormatted;
  final String? minAdvanceFormatted;
  SettingsData({
    this.earlyBooking,
    this.lateBooking,
    this.lateCancel,
    this.timeinterval,
    this.maxPartySize,
    this.haveAdvance,
    this.advanceAmount,
    this.advanceType,
    this.minChairs,
    this.minAdvance,
    this.otpVerify,
    this.viewType,
    this.advanceAmountFormatted,
    this.minAdvanceFormatted,
  });

  SettingsData copyWith({
    String? earlyBooking,
    String? lateBooking,
    String? lateCancel,
    String? timeinterval,
    String? maxPartySize,
    String? haveAdvance,
    String? advanceAmount,
    String? advanceType,
    String? minChairs,
    String? minAdvance,
    String? otpVerify,
    String? viewType,
    String? advanceAmountFormatted,
    String? minAdvanceFormatted,
  }) {
    return SettingsData(
      earlyBooking: earlyBooking ?? this.earlyBooking,
      lateBooking: lateBooking ?? this.lateBooking,
      lateCancel: lateCancel ?? this.lateCancel,
      timeinterval: timeinterval ?? this.timeinterval,
      maxPartySize: maxPartySize ?? this.maxPartySize,
      haveAdvance: haveAdvance ?? this.haveAdvance,
      advanceAmount: advanceAmount ?? this.advanceAmount,
      advanceType: advanceType ?? this.advanceType,
      minChairs: minChairs ?? this.minChairs,
      minAdvance: minAdvance ?? this.minAdvance,
      otpVerify: otpVerify ?? this.otpVerify,
      viewType: viewType ?? this.viewType,
      advanceAmountFormatted:
          advanceAmountFormatted ?? this.advanceAmountFormatted,
      minAdvanceFormatted: minAdvanceFormatted ?? this.minAdvanceFormatted,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'earlyBooking': earlyBooking,
      'lateBooking': lateBooking,
      'lateCancel': lateCancel,
      'timeinterval': timeinterval,
      'maxPartySize': maxPartySize,
      'haveAdvance': haveAdvance,
      'advanceAmount': advanceAmount,
      'advanceType': advanceType,
      'minChairs': minChairs,
      'minAdvance': minAdvance,
      'otpVerify': otpVerify,
      'viewType': viewType,
      'advanceAmountFormatted': advanceAmountFormatted,
      'minAdvanceFormatted': minAdvanceFormatted,
    };
  }

  factory SettingsData.fromMap(Map<String, dynamic> map) {
    return SettingsData(
      earlyBooking: _stringValue(map['earlyBooking']),
      lateBooking: _stringValue(map['lateBooking']),
      lateCancel: _stringValue(map['lateCancel']),
      timeinterval: _stringValue(map['timeinterval']),
      maxPartySize: _stringValue(map['maxPartySize']),
      haveAdvance: _stringValue(map['haveAdvance']),
      advanceAmount: _stringValue(map['advanceAmount']),
      advanceType: _stringValue(map['advanceType']),
      minChairs: _stringValue(map['minChairs']),
      minAdvance: _stringValue(map['minAdvance']),
      otpVerify: _stringValue(map['otpVerify']),
      viewType: _stringValue(map['viewType']),
      advanceAmountFormatted: _stringValue(map['advanceAmountFormatted']),
      minAdvanceFormatted: _stringValue(map['minAdvanceFormatted']),
    );
  }

  String toJson() => json.encode(toMap());

  factory SettingsData.fromJson(String source) =>
      SettingsData.fromMap(json.decode(source) as Map<String, dynamic>);

  @override
  String toString() {
    return 'SettingsData(earlyBooking: $earlyBooking, lateBooking: $lateBooking, lateCancel: $lateCancel, timeinterval: $timeinterval, maxPartySize: $maxPartySize, haveAdvance: $haveAdvance, advanceAmount: $advanceAmount, advanceType: $advanceType, minChairs: $minChairs, minAdvance: $minAdvance, otpVerify: $otpVerify, viewType: $viewType, advanceAmountFormatted: $advanceAmountFormatted, minAdvanceFormatted: $minAdvanceFormatted)';
  }

  @override
  bool operator ==(covariant SettingsData other) {
    if (identical(this, other)) return true;

    return other.earlyBooking == earlyBooking &&
        other.lateBooking == lateBooking &&
        other.lateCancel == lateCancel &&
        other.timeinterval == timeinterval &&
        other.maxPartySize == maxPartySize &&
        other.haveAdvance == haveAdvance &&
        other.advanceAmount == advanceAmount &&
        other.advanceType == advanceType &&
        other.minChairs == minChairs &&
        other.minAdvance == minAdvance &&
        other.otpVerify == otpVerify &&
        other.viewType == viewType &&
        other.advanceAmountFormatted == advanceAmountFormatted &&
        other.minAdvanceFormatted == minAdvanceFormatted;
  }

  @override
  int get hashCode {
    return earlyBooking.hashCode ^
        lateBooking.hashCode ^
        lateCancel.hashCode ^
        timeinterval.hashCode ^
        maxPartySize.hashCode ^
        haveAdvance.hashCode ^
        advanceAmount.hashCode ^
        advanceType.hashCode ^
        minChairs.hashCode ^
        minAdvance.hashCode ^
        otpVerify.hashCode ^
        viewType.hashCode ^
        advanceAmountFormatted.hashCode ^
        minAdvanceFormatted.hashCode;
  }

  int get maxPartySizeInt => int.tryParse(maxPartySize ?? '') ?? 50;
  int get lateBookingMinutes => int.tryParse(lateBooking ?? '') ?? 0;
  int get lateCancelMinutes => int.tryParse(lateCancel ?? '') ?? 0;
  int get timeIntervalMinutes => int.tryParse(timeinterval ?? '') ?? 15;
  int get minChairsInt => int.tryParse(minChairs ?? '') ?? 0;
  int get advanceAmountInt => int.tryParse(advanceAmount ?? '') ?? 0;
  int get minAdvanceInt => int.tryParse(minAdvance ?? '') ?? 0;
  double get advanceAmountValue => double.tryParse(advanceAmount ?? '') ?? 0;
  double get minAdvanceValue => double.tryParse(minAdvance ?? '') ?? 0;
  bool get hasAdvance => haveAdvance?.trim().toLowerCase() == 'yes';
}
