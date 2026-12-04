import 'dart:math';

import 'package:sideris/models/notification_rule/notification_rule_model.dart';
import 'package:sideris/utils/general_utils.dart';

class RecurrenceCalculationResponse {
  final DateTime? nextTrigger;
  final Exception? error;

  RecurrenceCalculationResponse({
    required this.nextTrigger,
    required this.error,
  });
}

class RecurrenceCalculator {
  static int _daysInMonth(int year, int month) {
    return DateTime(year, month + 1, 0).day;
  }

  static DateTime? computeDurationEndDate(
    DateTime startDate,
    ScheduleUnit? durationUnit,
    int? durationCount,
  ) {
    if (durationUnit == null || durationCount == null) return null;

    switch (durationUnit) {
      case ScheduleUnit.daily:
        return startDate.add(Duration(days: durationCount));
      case ScheduleUnit.weekly:
        return startDate.add(Duration(days: durationCount * 7));
      case ScheduleUnit.monthly:
        return _addMonths(startDate, durationCount);
      case ScheduleUnit.yearly:
        return _addMonths(startDate, durationCount * 12);
    }
  }

  static DateTime _addMonths(DateTime start, int months) {
    final totalMonths = (start.month - 1) + months;
    final year = start.year + totalMonths ~/ 12;
    final month = totalMonths % 12 + 1;
    final daysInTargetMonth = _daysInMonth(year, month);
    final day = start.day > daysInTargetMonth ? daysInTargetMonth : start.day;
    return DateTime(year, month, day, start.hour, start.minute, start.second);
  }

  // Will only return the next trigger date, without considering time.
  static DateTime _timeCropping(DateTime dateTime) {
    return DateTime(dateTime.year, dateTime.month, dateTime.day);
  }

  static DateTime _nextDailyDate({
    required DateTime searchDate,
    required List<int>? selectedWeekdays,
  }) {
    if (selectedWeekdays == null || selectedWeekdays.isEmpty) {
      return searchDate;
    }

    var candidate = searchDate;

    while (!selectedWeekdays.contains(candidate.weekday)) {
      candidate = candidate.add(const Duration(days: 1));
    }

    return candidate;
  }

  static DateTime _nextWeeklyDate({
    required DateTime searchDate,
    required int scheduleEvery,
    required List<int> selectedWeekdays,
  }) {
    final sortedWeekdays = [...selectedWeekdays]..sort();

    final weekStart = searchDate.subtract(
      Duration(days: searchDate.weekday - 1),
    );

    for (final weekday in sortedWeekdays) {
      final candidate = weekStart.add(Duration(days: weekday - 1));

      if (!candidate.isBefore(searchDate)) {
        return candidate;
      }
    }

    final nextWeekStart = weekStart.add(Duration(days: scheduleEvery * 7));
    return nextWeekStart.add(Duration(days: sortedWeekdays.first - 1));
  }

  static DateTime? _nextMonthlyDate({
    required int year,
    required int month,
    required int minimumDay,
    required List<int> selectedDays,
  }) {
    final lastDay = _daysInMonth(year, month);

    for (final day in selectedDays) {
      if (day >= minimumDay && day <= lastDay) {
        return DateTime(year, month, day);
      }
    }

    return null;
  }

  static DateTime? _nextYearlyDate({
    required int year,
    required int minimumMonth,
    required int minimumDay,
    required List<MapEntry<int, int>> selectedDates,
  }) {
    for (final selectedDate in selectedDates) {
      final month = selectedDate.key;
      final day = selectedDate.value;

      if (month < minimumMonth) {
        continue;
      }

      if (month == minimumMonth && day < minimumDay) {
        continue;
      }

      if (day > _daysInMonth(year, month)) {
        continue;
      }

      return DateTime(year, month, day);
    }

    return null;
  }

  static List<DateTime> _randomSlotsFor(
    DateTime triggerDate,
    NotificationRuleModel rule,
  ) {
    final seed =
        rule.id.hashCode ^
        triggerDate.year ^
        (triggerDate.month << 8) ^
        (triggerDate.day << 16);
    final rng = Random(seed);

    final startMin = rule.randomWindowStartMinutes!;
    final endMin = rule.randomWindowEndMinutes!;

    if (startMin >= endMin) {
      throw Exception("Random window start must be before window end");
    }

    final availableMinutes = endMin - startMin + 1;

    if (rule.randomCount! > availableMinutes) {
      throw Exception(
        "Random notification count exceeds available window minutes",
      );
    }

    final availableSlots = List.generate(
      availableMinutes,
      (index) => startMin + index,
    )..shuffle(rng);

    final minutesList = availableSlots.take(rule.randomCount!).toList()..sort();

    return minutesList.map((m) {
      return DateTime(
        triggerDate.year,
        triggerDate.month,
        triggerDate.day,
        m ~/ 60,
        m % 60,
      );
    }).toList();
  }

  static DateTime _dateFinder(
    NotificationRuleModel rule, {
    required DateTime now,
    DateTime? lastTriggeredAt,
  }) {
    if (rule.scheduleEvery == null || rule.scheduleUnit == null) {
      throw Exception('Schedule every and schedule unit must be provided');
    }

    if (rule.scheduleEvery! <= 0) {
      throw Exception('Schedule every must be greater than 0');
    }

    now = _timeCropping(now);
    final effectiveLastTriggeredAt = lastTriggeredAt ?? rule.lastTriggeredAt;

    var anchorDate = now.isAfter(rule.startDate)
        ? effectiveLastTriggeredAt ?? now
        : rule.startDate;

    anchorDate = _timeCropping(anchorDate);

    switch (rule.scheduleUnit!) {
      case ScheduleUnit.daily:
        final selectedWeekdays = rule.selectedDaysOfWeek;

        if (selectedWeekdays != null && selectedWeekdays.isNotEmpty) {
          if (rule.scheduleEvery != 1) {
            throw Exception(
              'scheduleEvery should be 1 when setting weekdays or weekends.',
            );
          }

          for (final weekday in selectedWeekdays) {
            if (weekday < 1 || weekday > 7) {
              throw Exception('Selected weekday must be between 1 and 7.');
            }
          }
        }

        var searchDate = effectiveLastTriggeredAt == null
            ? anchorDate
            : _timeCropping(
                effectiveLastTriggeredAt,
              ).add(Duration(days: rule.scheduleEvery!));

        return _nextDailyDate(
          searchDate: searchDate,
          selectedWeekdays: selectedWeekdays,
        );

      case ScheduleUnit.weekly:
        if (rule.selectedDaysOfWeek == null ||
            rule.selectedDaysOfWeek!.isEmpty) {
          throw Exception(
            'Selected days of week must be provided for weekly recurrence.',
          );
        }

        for (final weekday in rule.selectedDaysOfWeek!) {
          if (weekday < 1 || weekday > 7) {
            throw Exception('Selected weekday must be between 1 and 7.');
          }
        }

        var searchDate = effectiveLastTriggeredAt == null
            ? anchorDate
            : _timeCropping(effectiveLastTriggeredAt);

        if (effectiveLastTriggeredAt != null) {
          searchDate = searchDate.add(const Duration(days: 1));
        }

        return _nextWeeklyDate(
          searchDate: searchDate,
          scheduleEvery: rule.scheduleEvery!,
          selectedWeekdays: rule.selectedDaysOfWeek!,
        );

      case ScheduleUnit.monthly:
        if (rule.selectedMonthDays == null ||
            rule.selectedMonthDays!.isEmpty ||
            rule.selectedMonthDays!.first.selectedDaysOfMonth == null ||
            rule.selectedMonthDays!.first.selectedDaysOfMonth!.isEmpty) {
          throw Exception(
            "Selected month days must be provided for monthly recurrence.",
          );
        }

        final selectedDays = [
          ...rule.selectedMonthDays!.first.selectedDaysOfMonth!,
        ]..sort();

        var searchDate = effectiveLastTriggeredAt == null
            ? anchorDate
            : _timeCropping(effectiveLastTriggeredAt);

        if (effectiveLastTriggeredAt != null) {
          searchDate = searchDate.add(const Duration(days: 1));
        }

        while (true) {
          final candidate = _nextMonthlyDate(
            year: searchDate.year,
            month: searchDate.month,
            minimumDay: searchDate.day,
            selectedDays: selectedDays,
          );

          if (candidate != null) {
            return candidate;
          }

          searchDate = DateTime(
            searchDate.year,
            searchDate.month + rule.scheduleEvery!,
            1,
          );
        }

      case ScheduleUnit.yearly:
        if (rule.selectedMonthDays == null || rule.selectedMonthDays!.isEmpty) {
          throw Exception(
            'Selected month days must be provided for yearly recurrence.',
          );
        } else {
          for (var md in rule.selectedMonthDays!) {
            if (md.selectedMonth == null ||
                md.selectedDaysOfMonth == null ||
                md.selectedDaysOfMonth!.isEmpty) {
              throw Exception(
                'Selected month and days of month must be provided for each selected month.',
              );
            }
          }
        }

        final selectedDates = <MapEntry<int, int>>[];

        for (final monthDays in rule.selectedMonthDays!) {
          final month = monthDays.selectedMonth;
          final days = monthDays.selectedDaysOfMonth;

          if (month == null ||
              month < 1 ||
              month > 12 ||
              days == null ||
              days.isEmpty) {
            throw Exception(
              'Each yearly selection must contain a valid month and at least one day.',
            );
          }

          for (final day in days) {
            if (day < 1 || day > 31) {
              throw Exception('Selected day must be between 1 and 31.');
            }

            selectedDates.add(MapEntry(month, day));
          }
        }

        selectedDates.sort((a, b) {
          final monthComparison = a.key.compareTo(b.key);
          return monthComparison != 0
              ? monthComparison
              : a.value.compareTo(b.value);
        });

        var searchDate = effectiveLastTriggeredAt == null
            ? anchorDate
            : _timeCropping(effectiveLastTriggeredAt);

        if (effectiveLastTriggeredAt != null) {
          searchDate = searchDate.add(const Duration(days: 1));
        }

        while (true) {
          final candidate = _nextYearlyDate(
            year: searchDate.year,
            minimumMonth: searchDate.month,
            minimumDay: searchDate.day,
            selectedDates: selectedDates,
          );

          if (candidate != null) {
            return candidate;
          }

          searchDate = DateTime(searchDate.year + rule.scheduleEvery!, 1, 1);
        }
    }
  }

  static DateTime? _timeFinder(
    DateTime triggerDate,
    NotificationRuleModel rule, {
    required DateTime now,
  }) {
    if (rule.isSpecific) {
      if (rule.fixedTimes == null || rule.fixedTimes!.isEmpty) {
        throw Exception("Specific repetition but fixedTimes was not provided");
      }
      final times = [...rule.fixedTimes!]
        ..sort((first, second) {
          final firstMinutes = first.hour * 60 + first.minute;
          final secondMinutes = second.hour * 60 + second.minute;
          return firstMinutes.compareTo(secondMinutes);
        });

      for (var time in times) {
        triggerDate = triggerDate.copyWith(
          hour: time.hour,
          minute: time.minute,
        );

        if (now.isBefore(triggerDate)) {
          break;
        }
      }

      if (now.isBefore(triggerDate)) {
        return triggerDate;
      } else {
        return null;
      }
    } else if (rule.isInterval) {
      if (rule.intervalWindowStart == null ||
          rule.intervalWindowEnd == null ||
          rule.intervalEvery == null ||
          rule.intervalUnit == null ||
          rule.intervalEvery! <= 0 ||
          rule.intervalWindowStartMinutes! >= rule.intervalWindowEndMinutes!) {
        throw Exception(
          "Interval repetition but intervalWindowStart, intervalWindowEnd, intervalEvery, or intervalUnit was not provided or invalid",
        );
      }

      if (rule.intervalWindowStart!.isAfter(rule.intervalWindowEnd!) ||
          rule.intervalWindowStartMinutes! == rule.intervalWindowEndMinutes!) {
        throw Exception(
          "Interval window start must be before interval window end",
        );
      }

      DateTime slot = triggerDate.copyWith(
        hour: rule.intervalWindowStart!.hour,
        minute: rule.intervalWindowStart!.minute,
      );

      final windowEnd = triggerDate.copyWith(
        hour: rule.intervalWindowEnd!.hour,
        minute: rule.intervalWindowEnd!.minute,
      );
      final step = Duration(
        minutes: rule.intervalUnit == IntervalUnit.minute
            ? rule.intervalEvery!
            : rule.intervalEvery! * 60,
      );

      while (!slot.isAfter(windowEnd)) {
        if (slot.isAfter(now)) {
          return slot;
        }
        slot = slot.add(step);
      }

      return null;
    } else if (rule.isRandom) {
      if (rule.randomWindowStart == null ||
          rule.randomWindowEnd == null ||
          rule.randomCount == null ||
          rule.randomCount! <= 0 ||
          rule.randomWindowStartMinutes! >= rule.randomWindowEndMinutes!) {
        throw Exception("Random timing configuration is invalid");
      }

      final slots = _randomSlotsFor(triggerDate, rule);

      for (final slot in slots) {
        if (slot.isAfter(now)) return slot;
      }

      return null;
    } else {
      throw Exception("Repetition type not specified");
    }
  }

  static bool isRuleActive(
    NotificationRuleModel rule,
    DateTime evaluationTime,
  ) {
    if (rule.isOneTime && rule.startDate.isBefore(evaluationTime)) {
      return false;
    }

    if (rule.totalOccurrences != null && rule.totalOccurrences! <= 0) {
      return false;
    }

    if (rule.endDate != null &&
        !rule.isForever &&
        rule.endDate!.isBefore(evaluationTime)) {
      return false;
    }

    return true;
  }

  static RecurrenceCalculationResponse? computeNextTrigger(
    NotificationRuleModel rule, {
    DateTime? now,
  }) {
    now = now ?? DateTime.now();

    if (!isRuleActive(rule, now)) {
      return RecurrenceCalculationResponse(
        nextTrigger: null,
        error: Exception('Notification rule is not active'),
      );
    }

    if (rule.isOneTime) {
      if (rule.startDate.isAfter(now)) {
        return RecurrenceCalculationResponse(
          nextTrigger: rule.startDate,
          error: null,
        );
      } else {
        return RecurrenceCalculationResponse(
          nextTrigger: null,
          error: Exception('One-time notification has already occurred'),
        );
      }
    }

    DateTime candidateDate = rule.lastTriggeredAt != null
        ? _timeCropping(rule.lastTriggeredAt!)
        : _dateFinder(rule, now: now);

    DateTime? result;
    var guard = 0;
    while (result == null) {
      result = _timeFinder(candidateDate, rule, now: now);
      if (result == null) {
        candidateDate = _dateFinder(
          rule,
          lastTriggeredAt: candidateDate,
          now: now,
        );
      }
      if (++guard > 1000) {
        throw Exception(
          'Could not find a valid trigger within 1000 iterations — check rule configuration',
        );
      }
    }
    if (!isRuleActive(rule, result)) {
      return RecurrenceCalculationResponse(
        nextTrigger: null,
        error: Exception(
          'Notification rule is not active at the computed trigger time',
        ),
      );
    }
    return RecurrenceCalculationResponse(nextTrigger: result, error: null);
  }

  static int _dayNumber(DateTime value) {
    return DateTime.utc(
      value.year,
      value.month,
      value.day,
    ).difference(DateTime.utc(2005, 8, 10)).inDays;
  }

  static List<DateTime> computeNextTriggers(
    NotificationRuleModel rule, {
    int limit = 200,
    DateTime? now,
  }) {
    final List<DateTime> triggerList = [];
    DateTime cursor = now ?? DateTime.now();
    var remainingOccurrences = rule.totalOccurrences;

    for (var index = 0; index < limit; index++) {
      if (remainingOccurrences != null && remainingOccurrences <= 0) {
        break;
      }

      final generationRule = remainingOccurrences == rule.totalOccurrences
          ? rule
          : rule.copyWith(totalOccurrences: Optional(remainingOccurrences));
      final result = computeNextTrigger(generationRule, now: cursor);
      if (result == null ||
          result.error != null ||
          result.nextTrigger == null) {
        break;
      }

      cursor = result.nextTrigger!;
      triggerList.add(cursor);
      if (remainingOccurrences != null) {
        remainingOccurrences--;
      }
    }
    triggerList.sort((a, b) => a.compareTo(b));

    return triggerList;
  }

  static bool occursOnDay(NotificationRuleModel rule, DateTime day) {
    final target = dateOnly(day);
    final start = dateOnly(rule.startDate);

    if (target.isBefore(start)) return false;

    if (!rule.isForever &&
        rule.endDate != null &&
        target.isAfter(dateOnly(rule.endDate!))) {
      return false;
    }

    if (rule.isOneTime) {
      return target == start;
    }

    final every = rule.scheduleEvery;
    final unit = rule.scheduleUnit;

    if (every == null || every <= 0 || unit == null) {
      return false;
    }

    switch (unit) {
      case ScheduleUnit.daily:
        if (rule.selectedDaysOfWeek != null &&
            rule.selectedDaysOfWeek!.isNotEmpty &&
            !rule.selectedDaysOfWeek!.contains(target.weekday)) {
          return false;
        }

        return (_dayNumber(target) - _dayNumber(start)) % every == 0;

      case ScheduleUnit.weekly:
        final weekdays = rule.selectedDaysOfWeek;

        if (weekdays == null ||
            weekdays.isEmpty ||
            !weekdays.contains(target.weekday)) {
          return false;
        }

        final startWeek = _dayNumber(start) - (start.weekday - 1);
        final targetWeek = _dayNumber(target) - (target.weekday - 1);

        return ((targetWeek - startWeek) ~/ 7) % every == 0;

      case ScheduleUnit.monthly:
        final monthDays = rule.selectedMonthDays;
        final selectedDays = monthDays?.isNotEmpty == true
            ? monthDays!.first.selectedDaysOfMonth
            : null;

        if (selectedDays == null || !selectedDays.contains(target.day)) {
          return false;
        }

        final monthDifference =
            (target.year - start.year) * 12 + target.month - start.month;

        return monthDifference >= 0 && monthDifference % every == 0;

      case ScheduleUnit.yearly:
        final monthDays = rule.selectedMonthDays;

        if (monthDays == null) return false;

        final matchingMonth = monthDays.where(
          (value) =>
              value.selectedMonth == target.month &&
              value.selectedDaysOfMonth?.contains(target.day) == true,
        );

        if (matchingMonth.isEmpty) return false;

        final yearDifference = target.year - start.year;
        return yearDifference >= 0 && yearDifference % every == 0;
    }
  }
}
