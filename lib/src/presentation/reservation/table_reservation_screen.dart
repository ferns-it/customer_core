import 'package:auto_route/auto_route.dart';
import 'package:calendar_date_picker2/calendar_date_picker2.dart';
import 'package:flutter/services.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:material_ui/material_ui.dart';

import 'package:customer_core/src/application/core/time_dropdown_provider.dart';
import 'package:customer_core/src/application/table/table_provider.dart';
import 'package:customer_core/src/application/user/user_provider.dart';
import 'package:customer_core/src/core/theme/app_colors.dart';
import 'package:customer_core/src/core/theme/custom_text_styles.dart';
import 'package:customer_core/src/core/utils/alert_dialogs.dart';
import 'package:customer_core/src/core/utils/ui_utils.dart';
import 'package:customer_core/src/core/routes/routes.gr.dart';
import 'package:customer_core/src/presentation/widgets/get_provider_view.dart';
import 'package:customer_core/src/presentation/widgets/time_dropdown.dart';
import 'package:customer_core/src/presentation/reservation/table_reservation_advance_screen.dart';

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

bool _isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

@RoutePage()
class TableReservationScreen extends GetProviderView<TableProvider> {
  const TableReservationScreen({super.key});

  static const double _bottomSheetHeight = 100;

  @override
  Widget build(BuildContext context) {
    final tableListener = listener(context);
    final tableProvider = notifier(context);
    final userListener = listener2<UserProvider>(context);
    final timeDropdownProvider = listener2<TimeDropdownProvider>(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final styles = context.customTextTheme;

    if (!tableListener.isReservationSettingsLoaded &&
        !tableListener.isReservationSettingsLoading &&
        !tableListener.hasAttemptedReservationSettings) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        tableProvider.fetchReservationSettings();
      });
    }

    void selectDate(DateTime date) {
      HapticFeedback.lightImpact();
      tableProvider.onChangeReservationDate(date);
      timeDropdownProvider.updateSelectedDate(date);
    }

    Future<void> openCalendar() async {
      final calendarScheme = colorScheme.copyWith(
        primary: colorScheme.primary, // selected date
        onPrimary: Colors.white, // text on selected date
        surface: Colors.white, // background
        onSurface: Colors.black, // month, year, arrows, text
        onSurfaceVariant: Colors.black54, // secondary text and icons
      );

      await showModalBottomSheet(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        backgroundColor: calendarScheme.surface,
        builder: (sheetContext) => Theme(
          data: Theme.of(sheetContext).copyWith(colorScheme: calendarScheme),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              defaultScreenPadding,
              16,
              defaultScreenPadding,
              96 + MediaQuery.of(sheetContext).padding.bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Pick a date',
                  style: styles.text16W600.copyWith(
                    color: calendarScheme.onSurface,
                  ),
                ),
                verticalSpaceSmall,
                CalendarDatePicker2(
                  config: CalendarDatePicker2Config(
                    selectableDayPredicate: (date) => date.isAfter(
                      DateTime.now().subtract(const Duration(days: 1)),
                    ),
                    selectedDayHighlightColor: calendarScheme.primary,
                    daySplashColor: calendarScheme.primary.withOpacity(0.12),
                    dayTextStyle: const TextStyle(color: Colors.black),
                    selectedDayTextStyle: TextStyle(
                      color: calendarScheme.onPrimary,
                    ),
                    disabledDayTextStyle: const TextStyle(
                      color: Colors.black26,
                    ),
                    weekdayLabelTextStyle: const TextStyle(
                      color: Colors.black54,
                    ),
                    controlsTextStyle: const TextStyle(color: Colors.black),
                  ),
                  value: [tableListener.reservationDate],
                  onValueChanged: (dates) {
                    selectDate(dates.first);
                    Navigator.of(sheetContext).pop();
                  },
                ),
              ],
            ),
          ),
        ),
      );
    }

    Future<void> onBookTable() async {
      if (userListener.userData?.user.userID == null) {
        context.router.push(LoginScreenRoute());
        return;
      }
      if (tableProvider.isReservationSettingsLoading) {
        AlertDialogs.showInfo('Reservation settings are still loading');
        return;
      }

      if (!tableProvider.isReservationSettingsLoaded) {
        await tableProvider.retryReservationSettings();
      }

      if (!tableProvider.isReservationSettingsLoaded) {
        AlertDialogs.showError(
          'Could not load reservation settings. Please try again.',
        );
        return;
      }
      if (timeDropdownProvider.timeNotSelected) {
        AlertDialogs.showInfo('Please select booking time', context: context);
        return;
      }

      if (tableProvider.reservationFormKey.currentState?.saveAndValidate() !=
          true) {
        return;
      }

      FocusScope.of(context).unfocus();
      final reserved = await tableProvider.reserveADiningTable(
        reservationTime: timeDropdownProvider.selectedTimeAsTimeOfDay!,
      );
      if (!context.mounted) return;
      if (reserved) {
        timeDropdownProvider.clearValues();
        tableProvider.clearValues();
        return;
      }

      if (tableProvider.otpPending) {
        while (context.mounted && tableProvider.otpPending) {
          final otpController = TextEditingController();
          var enteredOtp = '';
          final otp = await showDialog<String>(
            context: context,
            barrierDismissible: false,
            builder: (dialogContext) => AlertDialog(
              title: const Text('Verify your email'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Enter the code sent to ${tableProvider.otpEmail}.'),
                  const SizedBox(height: 16),
                  TextField(
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: (value) => enteredOtp = value,
                    decoration: const InputDecoration(
                      labelText: 'Verification code',
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Theme.of(context).colorScheme.onPrimary,
                  ),
                  onPressed: () =>
                      Navigator.of(dialogContext).pop(enteredOtp.trim()),
                  child: const Text('Verify'),
                ),
              ],
            ),
          );
          otpController.dispose();
          if (otp == null || otp.isEmpty) {
            tableProvider.cancelOtpVerification();
            return;
          }
          final verified = await tableProvider.verifyOtpAndReserve(
            otp: otp,
            reservationTime: timeDropdownProvider.selectedTimeAsTimeOfDay!,
          );
          if (verified) {
            timeDropdownProvider.clearValues();
            tableProvider.clearValues();
            return;
          }
        }
        return;
      }

      if (tableProvider.needsAdvancePayment && context.mounted) {
        final booked = await Navigator.of(context).push<bool>(
          MaterialPageRoute(
            builder: (_) => TableReservationAdvanceScreen(
              reservationTime: timeDropdownProvider.selectedTimeAsTimeOfDay!,
            ),
          ),
        );
        if (booked == true) timeDropdownProvider.clearValues();
      }
    }

    final date = tableListener.reservationDate;
    final summaryDate =
        '${_weekdays[date.weekday - 1]}, ${date.day} ${_months[date.month - 1]}';
    final timeSelected = !timeDropdownProvider.timeNotSelected;
    final timeText = timeSelected
        ? timeDropdownProvider.selectedTimeAsTimeOfDay!.format(context)
        : 'Select time';
    final guestsCount = tableListener.totalChair;
    final guestsText = '$guestsCount guest${guestsCount == 1 ? '' : 's'}';
    final canBook = timeSelected && !tableListener.isReservingTable;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'Book a Table',
          style: styles.text20W600.copyWith(
            color: context.customTextTheme.color,
          ),
        ),
      ),
      bottomSheet: Visibility(
        visible: MediaQuery.viewInsetsOf(context).bottom == 0.0,
        child: SafeArea(
          top: false,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            decoration: BoxDecoration(
              color: colorScheme.surface,
              border: Border(
                top: BorderSide(color: theme.dividerColor.withOpacity(0.5)),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.06),
                  blurRadius: 20,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.event_outlined,
                            size: 16,
                            color: theme.hintColor,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '$summaryDate | $timeText',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: styles.text14W600.copyWith(
                                color: timeSelected
                                    ? colorScheme.primary
                                    : theme.hintColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.groups_outlined,
                            size: 16,
                            color: theme.hintColor,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            guestsText,
                            style: styles.text12W500.copyWith(
                              color: theme.hintColor,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 150,
                  child: _BookButton(
                    canBook: canBook,
                    isReserving: tableListener.isReservingTable,
                    onPressed: onBookTable,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: FormBuilder(
        key: tableProvider.reservationFormKey,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            defaultScreenPadding,
            10,
            defaultScreenPadding,
            _bottomSheetHeight + 24,
          ),
          children: [
            // if (tableListener.hasAttemptedReservationSettings &&
            //     !tableListener.isReservationSettingsLoaded &&
            //     !tableListener.isReservationSettingsLoading)
            //   Padding(
            //     padding: const EdgeInsets.only(bottom: 12),
            //     child: OutlinedButton.icon(
            //       onPressed: tableProvider.retryReservationSettings,
            //       icon: const Icon(Icons.refresh),
            //       label: const Text(
            //         'Could not load reservation settings. Retry',
            //       ),
            //     ),
            //   ),
            _SectionCard(
              icon: Icons.event_outlined,
              title: 'Choose date & time',
              trailing: IconButton(
                tooltip: 'Open calendar',
                onPressed: openCalendar,
                icon: const Icon(Icons.calendar_month_outlined, size: 20),
                style: IconButton.styleFrom(
                  foregroundColor: colorScheme.primary,
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(40, 40),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _DateStrip(selected: date, onSelected: selectDate),
                  verticalSpaceRegular,
                  Text(
                    'Booking time',
                    style: styles.text12W600.copyWith(color: theme.hintColor),
                  ),
                  verticalSpaceTiny,
                  const TimeDropdown(),
                ],
              ),
            ),
            verticalSpaceSmall,
            _SectionCard(
              icon: Icons.groups_outlined,
              title: 'Party size',
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Up to ${tableListener.maxPartySize} guests.\nTap the number to type.',
                      style: styles.text12W500.copyWith(
                        color: theme.hintColor,
                        height: 1.4,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  _PartySizeStepper(
                    value: tableListener.totalChair,
                    max: tableListener.maxPartySize,
                    onChanged: tableProvider.setTotalChair,
                  ),
                ],
              ),
            ),
            verticalSpaceSmall,
            _SectionCard(
              icon: Icons.person_outline,
              title: 'Contact details',
              child: Column(
                children: [
                  _ReservationTextField(
                    name: 'name',
                    label: 'Booking person name',
                    prefixIcon: Icons.badge_outlined,
                    textInputAction: TextInputAction.next,
                    validator: FormBuilderValidators.required(),
                  ),
                  verticalSpaceRegular,
                  _ReservationTextField(
                    name: 'phone',
                    label: 'Phone number',
                    prefixIcon: Icons.phone_outlined,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                    validator: FormBuilderValidators.compose([
                      FormBuilderValidators.required(),
                      FormBuilderValidators.phoneNumber(),
                    ]),
                  ),
                  verticalSpaceRegular,
                  _ReservationTextField(
                    name: 'email',
                    label: 'Email',
                    prefixIcon: Icons.email_outlined,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    validator: FormBuilderValidators.compose([
                      FormBuilderValidators.required(),
                      FormBuilderValidators.email(),
                    ]),
                  ),
                  verticalSpaceRegular,
                  _ReservationTextField(
                    name: 'message',
                    label: 'Message to restaurant (optional)',
                    prefixIcon: Icons.chat_bubble_outline,
                    keyboardType: TextInputType.multiline,
                    textInputAction: TextInputAction.done,
                    maxLines: 3,
                    alignLabelWithHint: true,
                  ),
                ],
              ),
            ),
            verticalSpaceSmall,
            _EmailUpdatesRow(email: userListener.userData?.user.userEmail),
          ],
        ),
      ),
    );
  }
}

class _BookButton extends StatelessWidget {
  const _BookButton({
    required this.canBook,
    required this.isReserving,
    required this.onPressed,
  });

  final bool canBook;
  final bool isReserving;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    if (isReserving) {
      return FilledButton(
        style: _bookStyle(
          context,
          backgroundColor: colorScheme.primary.withOpacity(0.5),
        ),
        onPressed: null,
        child: const SizedBox(
          height: 22,
          width: 22,
          child: CircularProgressIndicator(
            strokeWidth: 2.5,
            strokeCap: StrokeCap.round,
            valueColor: AlwaysStoppedAnimation(AppColors.kWhite),
          ),
        ),
      );
    }

    return canBook
        ? FilledButton(
            style: _bookStyle(context),
            onPressed: onPressed,
            child: const Text('Book a Table'),
          )
        : OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: colorScheme.primary,
              side: BorderSide(color: colorScheme.primary.withOpacity(0.5)),
              minimumSize: const Size(140, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: onPressed,
            child: const Text('Book a Table'),
          );
  }

  static ButtonStyle _bookStyle(
    BuildContext context, {
    Color? backgroundColor,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return FilledButton.styleFrom(
      backgroundColor: backgroundColor ?? colorScheme.primary,
      disabledBackgroundColor: backgroundColor == null
          ? null
          : colorScheme.primary.withOpacity(0.5),
      foregroundColor: AppColors.kWhite,
      minimumSize: const Size(140, 48),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    );
  }
}

class _ReservationTextField extends StatelessWidget {
  const _ReservationTextField({
    required this.name,
    required this.label,
    this.prefixIcon,
    this.keyboardType,
    this.textInputAction,
    this.maxLines = 1,
    this.inputFormatters,
    this.alignLabelWithHint = false,
    this.validator,
  });

  final String name;
  final String label;
  final IconData? prefixIcon;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final int maxLines;
  final List<TextInputFormatter>? inputFormatters;
  final bool alignLabelWithHint;
  final String? Function(String?)? validator;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return FormBuilderTextField(
      name: name,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      maxLines: maxLines,
      inputFormatters: inputFormatters,
      validator: validator,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      style: TextStyle(color: Colors.black),
      decoration: InputDecoration(
        labelText: label,
        alignLabelWithHint: alignLabelWithHint,
        prefixIcon: prefixIcon != null
            ? Icon(prefixIcon, size: 20, color: theme.hintColor)
            : null,
        errorMaxLines: 2,
        border: _inputBorder(theme.dividerColor),
        enabledBorder: _inputBorder(theme.dividerColor),
        focusedBorder: _inputBorder(colorScheme.primary),
        errorBorder: _inputBorder(AppColors.kRed),
        focusedErrorBorder: _inputBorder(AppColors.kRed),
        labelStyle: TextStyle(
          color: theme.hintColor,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        floatingLabelStyle: TextStyle(
          color: colorScheme.primary,
          fontWeight: FontWeight.w600,
        ),
        errorStyle: const TextStyle(
          color: AppColors.kRed,
          fontSize: 11,
          height: 1.2,
        ),
        contentPadding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      ),
    );
  }

  static OutlineInputBorder _inputBorder(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: color),
  );
}

class _EmailUpdatesRow extends StatelessWidget {
  const _EmailUpdatesRow({this.email});

  final String? email;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: colorScheme.surfaceVariant.withOpacity(0.4),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: theme.dividerColor.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            Icon(Icons.email_outlined, size: 18, color: theme.hintColor),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Booking updates will be sent to ${email ?? 'your email'}',
                style: context.customTextTheme.text12W500.copyWith(
                  color: theme.hintColor,
                  height: 1.3,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PartySizeStepper extends StatefulWidget {
  const _PartySizeStepper({
    required this.value,
    required this.max,
    required this.onChanged,
  });

  final int value;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  State<_PartySizeStepper> createState() => _PartySizeStepperState();
}

class _PartySizeStepperState extends State<_PartySizeStepper> {
  late final TextEditingController _controller = TextEditingController(
    text: '${widget.value}',
  );
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _setText('${widget.value}');
    });
  }

  @override
  void didUpdateWidget(covariant _PartySizeStepper old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value &&
        int.tryParse(_controller.text) != widget.value) {
      _setText('${widget.value}');
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _setText(String text) {
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _onTyped(String text) {
    final n = int.tryParse(text);
    if (n == null) return;
    final clamped = n.clamp(1, widget.max);
    widget.onChanged(clamped);
    if (clamped != n) _setText('$clamped');
  }

  void _increment() {
    if (widget.value >= widget.max) return;
    HapticFeedback.lightImpact();
    widget.onChanged(widget.value + 1);
  }

  void _decrement() {
    if (widget.value <= 1) return;
    HapticFeedback.lightImpact();
    widget.onChanged(widget.value - 1);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _StepButton(
          icon: Icons.remove,
          onPressed: widget.value <= 1 ? null : _decrement,
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 56,
          height: 40,
          child: TextField(
            controller: _controller,
            focusNode: _focus,
            textAlign: TextAlign.center,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            maxLength: 3,
            style: context.customTextTheme.text16W700.copyWith(
              color: context.customTextTheme.color,
            ),
            decoration: InputDecoration(
              counterText: '',
              filled: true,
              fillColor: colorScheme.surfaceVariant.withOpacity(0.5),
              contentPadding: const EdgeInsets.symmetric(vertical: 8),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: colorScheme.primary),
              ),
            ),
            onChanged: _onTyped,
          ),
        ),
        const SizedBox(width: 8),
        _StepButton(
          icon: Icons.add,
          onPressed: widget.value >= widget.max ? null : _increment,
        ),
      ],
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final enabled = onPressed != null;

    return IconButton(
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: enabled
            ? colorScheme.primary.withOpacity(0.1)
            : theme.disabledColor,
        foregroundColor: enabled ? colorScheme.primary : theme.disabledColor,
        shape: const CircleBorder(),
        minimumSize: const Size(36, 36),
        padding: EdgeInsets.zero,
      ),
      icon: Icon(icon, size: 20),
    );
  }
}

class _DateStrip extends StatelessWidget {
  const _DateStrip({required this.selected, required this.onSelected});

  final DateTime selected;
  final ValueChanged<DateTime> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final today = DateTime.now();
    final days = List.generate(
      14,
      (i) => DateTime(today.year, today.month, today.day + i),
    );

    return SizedBox(
      height: 84,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: days.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final d = days[i];
          final isSelected = _isSameDay(d, selected);
          final isToday = _isSameDay(d, today);

          return InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => onSelected(d),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 64,
              padding: const EdgeInsets.symmetric(vertical: 4),
              decoration: BoxDecoration(
                color: isSelected
                    ? colorScheme.primary
                    : theme.disabledColor.withOpacity(0.2),
                borderRadius: BorderRadius.circular(16),
                border: isToday && !isSelected
                    ? Border.all(
                        color: colorScheme.primary.withOpacity(0.35),
                        width: 1.5,
                      )
                    : null,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    i == 0 ? 'Today' : _weekdays[d.weekday - 1],
                    style: context.customTextTheme.text12W600.copyWith(
                      color: isSelected
                          ? colorScheme.onPrimary
                          : (isToday ? colorScheme.primary : theme.hintColor),
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${d.day}',
                    style: context.customTextTheme.text16W700.copyWith(
                      color: isSelected
                          ? colorScheme.onPrimary
                          : theme.hintColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _months[d.month - 1],
                    style: context.customTextTheme.text10W400.copyWith(
                      color: isSelected
                          ? colorScheme.onPrimary.withOpacity(0.9)
                          : theme.hintColor,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.icon,
    required this.title,
    required this.child,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.dividerColor.withOpacity(0.35)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: colorScheme.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 20, color: colorScheme.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: context.customTextTheme.text14W600.copyWith(
                    color: context.customTextTheme.color,
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}
