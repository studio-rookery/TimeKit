//
//  Calendar.swift
//  TimeKit
//
//  Created by hirano masaki on 2019/01/23.
//

import Foundation

extension Calendar {

    /// gregorian calendar +00:00
    static internal let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US_POSIX")
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }()
}

private extension Calendar {

    /// The gregorian calendar in the same time zone
    var gregorian: Calendar {
        guard identifier != .gregorian else {
            return self
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }

    func baseDate() -> Date {
        let referenceDate = Date.referenceDate
        let offset = TimeInterval(timeZone.secondsFromGMT(for: referenceDate))
        return referenceDate.addingTimeInterval(-offset)
    }
    
    func periodOffset(_ component: Component, for date: Date) -> Int {
        let base = baseDate()
        if identifier == .gregorian {
            let start = dateInterval(of: component, for: date)!.start
            return dateComponents([component], from: base, to: start).value(for: component)!
        }

        // Count from the same month or year start used by startDate(of:).
        let reference = dateInterval(of: component, for: base)!.start
        let whole = dateComponents([component], from: reference, to: date).value(for: component)!

        // Whole units truncate toward zero and can round at a boundary. Check both
        // ends of the candidate range using the same calendar addition as dateRange(in:).
        if date < self.date(byAdding: component, value: whole, to: reference)! {
            return whole - 1
        }
        if date >= self.date(byAdding: component, value: whole + 1, to: reference)! {
            return whole + 1
        }
        return whole
    }
    
    func startDate<T: ReferenceDateStrideable>(of component: Component, for value: T) -> Date {
        let date = baseDate()
        let startDate = dateInterval(of: component, for: date)!.start
        return self.date(byAdding: component, value: value.intervalSinceReferenceDate, to: startDate)!
    }
}

// MARK: - Date

public extension Calendar {
    
    /// Returns first moment of a given Day, as a Date
    ///
    /// - Parameter day: the day to search.
    /// - Returns: first moment of a given Day.
    func startDate(of day: Day) -> Date {
        // A Day is a civil date, so this asks for the same year, month and day in the local time zone.
        // Adding days with the calendar would count only the days that exist locally and drift by one
        // after a zone skips a date, like Pacific/Apia on 2011-12-30. A skipped date resolves to the
        // start of the next date, so anything derived from it, like its month, is the next date's too.
        let utcDate = Date(timeIntervalSinceReferenceDate: TimeInterval(day.intervalSinceReferenceDate) * 86_400)
        // Without the era, a year before the common era would be read as a year of the common era
        let components = Calendar.utc.dateComponents([.era, .year, .month, .day], from: utcDate)
        return gregorian.date(from: components)!
    }
    
    /// Returns first moment of a given Month, as a Date
    ///
    /// - Parameter month: the month to search.
    /// - Returns: first moment of a given Month.
    func startDate(of month: Month) -> Date {
        return startDate(of: .month, for: month)
    }
    
    /// Returns first moment of a given Year, as a Date
    ///
    /// - Parameter year: the year to search.
    /// - Returns: first moment of a given Year.
    func startDate(of year: Year) -> Date {
        return startDate(of: .year, for: year)
    }
}

// MARK: - Day

public extension Calendar {
    
    /// Returns a Day containing a given Date.
    ///
    /// - Parameter date: the date to search.
    /// - Returns: a Day containing a given Date.
    func day(for date: Date) -> Day {
        // A Day is a civil date, so it is the number of whole days between local midnight of the
        // reference date and the local wall-clock time of `date`. Computing it from the time zone
        // offset keeps this constant time; `dateComponents(_:from:to:)` walks the calendar instead
        // and is far too slow to call once per event while scrolling.
        let offset = TimeInterval(timeZone.secondsFromGMT(for: date))
        let localInterval = date.timeIntervalSinceReferenceDate + offset
        return Day(intervalSinceReferenceDate: Int((localInterval / 86_400).rounded(.down)))
    }
    
    /// Returns a first Day of a given Month.
    ///
    /// - Parameter month: the month to search.
    /// - Returns: a first Day of a given Month.
    func firstDay(of month: Month) -> Day {
        return day(for: startDate(of: month))
    }
    
    /// Returns a last Day of a given Month.
    ///
    /// - Parameter month: the month to search.
    /// - Returns: a last Day of a given Month.
    func lastDay(of month: Month) -> Day {
        return firstDay(of: month.next).previous
    }
    
    /// Returns a first Day of a given Year.
    ///
    /// - Parameter year: the year to search.
    /// - Returns: a first Day of a given Year.
    func firstDay(of year: Year) -> Day {
        return day(for: startDate(of: year))
    }
    
    /// Returns a last Day of a given Year.
    ///
    /// - Parameter year: the year to search.
    /// - Returns: a last Day of a given Year.
    func lastDay(of year: Year) -> Day {
        return firstDay(of: year.next).previous
    }
    
    /// Returns a Boolean value indicating whether a given day is beginning of month.
    ///
    /// - Parameter day: the day to search.
    /// - Returns: true if the day is beginning of month; otherwise, false.
    func isFirstDayOfMonth(_ day: Day) -> Bool {
        return firstDay(of: month(for: day)) == day
    }
    
    /// Returns a Day.Components from a given Day.
    ///
    /// - Parameter day: the day to get components.
    /// - Returns: a Day.Components from a given Day.
    func dayComponents(from day: Day) -> Day.Components {
        let components = dateComponents([.year, .month, .day], from: startDate(of: day))
        return Day.Components(dateComponents: components)!
    }
    
    /// Returns a Day.Components from a given start Day to end Day.
    ///
    /// - Parameters:
    ///   - start: the start day.
    ///   - end: the end day.
    /// - Returns: a Day.Components from a given start Day to end Day.
    func dayComponents(from start: Day, to end: Day) -> Day.Components {
        let components = dateComponents([.year, .month, .day], from: startDate(of: start), to: startDate(of: end))
        return Day.Components(dateComponents: components)!
    }

    /// Returns a Day from a given Day.Components.
    ///
    /// - Parameter dayComponents: the components to create day.
    /// - Returns: a Day from a given Day.Components.
    func day(from dayComponents: Day.Components) -> Day {
        let dateComponents = DateComponents(year: dayComponents.year, month: dayComponents.month, day: dayComponents.day)
        let date = self.date(from: dateComponents)!
        return day(for: date)
    }
}

// MARK: - Month

public extension Calendar {
    
    /// Returns a Month containing a given Date.
    ///
    /// - Parameter date: the date to search.
    /// - Returns: Month containing a given Date.
    func month(for date: Date) -> Month {
        let interval = periodOffset(.month, for: date)
        return Month(intervalSinceReferenceDate: interval)
    }
    
    /// Returns a Month containing a given Day.
    ///
    /// - Parameter day: the day to search.
    /// - Returns: a Month containing a given Day.
    func month(for day: Day) -> Month {
        return month(for: startDate(of: day))
    }
    
    /// Returns a first Month of a given Year.
    ///
    /// - Parameter year: the year to search.
    /// - Returns: a first Month of a given Year.
    func firstMonth(of year: Year) -> Month {
        return month(for: startDate(of: year))
    }
    
    /// Returns a last Month of a given Year.
    ///
    /// - Parameter year: the year to search.
    /// - Returns: a last Month of a given Year.
    func lastMonth(of year: Year) -> Month {
        return firstMonth(of: year.next).previous
    }
    
    /// Returns a Month.Components from a given Month.
    ///
    /// - Parameter month: the month to get components.
    /// - Returns: a Month.Components from a given Month.
    func monthComponents(from month: Month) -> Month.Components {
        let components = dateComponents([.year, .month], from: startDate(of: month))
        return Month.Components(dateComponents: components)!
    }
    
    /// Returns a Month.Components from a given start Month to end Month.
    ///
    /// - Parameters:
    ///   - start: the start month.
    ///   - end: the end month.
    /// - Returns: a Month.Components from a given start Month to end Month.
    func monthComponents(from start: Month, to end: Month) -> Month.Components {
        let components = dateComponents([.year, .month], from: startDate(of: start), to: startDate(of: end))
        return Month.Components(dateComponents: components)!
    }
    
    /// Returns a Month from a given Month.Components.
    ///
    /// - Parameter monthComponents: the components to create month.
    /// - Returns: a Month from a given Month.Components.
    func month(from monthComponents: Month.Components) -> Month {
        let dateComponents = DateComponents(year: monthComponents.year, month: monthComponents.month)
        let date = self.date(from: dateComponents)!
        return month(for: date)
    }
}

// MARK: - Year

public extension Calendar {
    
    /// Returns a Year containing a given Date.
    ///
    /// - Parameter date: the date to search.
    /// - Returns: a Year containing a given Date.
    func year(for date: Date) -> Year {
        let interval = periodOffset(.year, for: date)
        return Year(intervalSinceReferenceDate: interval)
    }
    
    /// Returns a Year containing a given Day.
    ///
    /// - Parameter day: the day to search.
    /// - Returns: a Year containing a given Day.
    func year(for day: Day) -> Year {
        return year(for: startDate(of: day))
    }
    
    /// Returns a Year containing a given Month.
    ///
    /// - Parameter month: the month to search.
    /// - Returns: a Year containing a given Month.
    func year(for month: Month) -> Year {
        return year(for: startDate(of: month))
    }
    
    /// Returns a Year.Components from a given Year.
    ///
    /// - Parameter year: the year to get components.
    /// - Returns: a Year.Components from a given Year.
    func yearComponents(from year: Year) -> Year.Components {
        let components = dateComponents([.year], from: startDate(of: year))
        return Year.Components(dateComponents: components)!
    }
    
    /// Returns a Year.Components from a given start Year to end Year.
    ///
    /// - Parameters:
    ///   - start: the start year.
    ///   - end: the end year.
    /// - Returns: a Year.Components from a given start Year to end Year.
    func yearComponents(from start: Year, to end: Year) -> Year.Components {
        let components = dateComponents([.year], from: startDate(of: start), to: startDate(of: end))
        return Year.Components(dateComponents: components)!
    }
    
    /// Returns a Year from a given Year.Components.
    ///
    /// - Parameter yearComponents: the components to create year.
    /// - Returns: a Year from a given Year.Components.
    func year(from yearComponents: Year.Components) -> Year {
        let dateComponents = DateComponents(year: yearComponents.year)
        let date = self.date(from: dateComponents)!
        return year(for: date)
    }
}

// MARK: - WeekDay

public extension Calendar {
    
    /// Returns a Weekday for a given Date.
    ///
    /// - Parameter date: the date to search.
    /// - Returns: a Weekday for a given Date.
    func weekday(for date: Date) -> Weekday {
        let weekday = dateComponents([.weekday], from: date).weekday!
        return Weekday(rawValue: weekday)
    }
    
    /// Returns a Weekday for a given Day.
    ///
    /// - Parameter day: the day to search.
    /// - Returns: a Weekday for a given Day.
    func weekday(for day: Day) -> Weekday {
        return weekday(for: startDate(of: day))
    }
    
    /// Returns a last day of a given weekday before a given Day.
    ///
    /// - Parameters:
    ///   - weekday: the specified weekday.
    ///   - day: the specified day.
    /// - Returns: a last day of a given weekday before a given Day.
    func previous(_ weekday: Weekday, before day: Day) -> Day {
        let weekdayOfDay = self.weekday(for: day)
        let distance = weekdayOfDay.distance(toPrevious: weekday)
        return day.advanced(by: distance)
    }
    
    /// Returns a next day of a given weekday after a given Day.
    ///
    /// - Parameters:
    ///   - weekday: the specified weekday.
    ///   - day: the specified day.
    /// - Returns: a next day of a given weekday after a given Day.
    func next(_ weekday: Weekday, after day: Day) -> Day {
        let weekdayOfDay = self.weekday(for: day)
        let distance = weekdayOfDay.distance(toNext: weekday)
        return day.advanced(by: distance)
    }
    
    /// Returns a last day of a given weekday on or before a given Day.
    ///
    /// - Parameters:
    ///   - weekday: the specified weekday.
    ///   - day: the specified day.
    /// - Returns: a last day of a given weekday on or before a given Day.
    func previous(_ weekday: Weekday, onOrBefore day: Day) -> Day {
        if self.weekday(for: day) == weekday {
            return day
        } else {
            return previous(weekday, before: day)
        }
    }
    
    /// Returns a next day of a given weekday on or after a given Day.
    ///
    /// - Parameters:
    ///   - weekday: the specified weekday.
    ///   - day: the specified day.
    /// - Returns: a next day of a given weekday on or after a given Day.
    func next(_ weekday: Weekday, onOrAfter day: Day) -> Day {
        if self.weekday(for: day) == weekday {
            return day
        } else {
            return next(weekday, after: day)
        }
    }
}

// MARK: - Range / ClosedRange

public extension Calendar {
    
    /// Returns a range of dates in a given Day.
    ///
    /// - Parameter day: the day to search.
    /// - Returns: a range of dates in a given Day.
    func dateRange(in day: Day) -> Range<Date> {
        startDate(of: day) ..< startDate(of: day.next)
    }
    
    /// Returns a range of dates in a given range of Days.
    ///
    /// - Parameter days: the range of days to search.
    /// - Returns: a range of dates in a given range of Days.
    func dateRange(in days: Range<Day>) -> Range<Date> {
        startDate(of: days.lowerBound) ..< startDate(of: days.upperBound)
    }
    
    /// Returns a range of dates in a given closed range of Days.
    ///
    /// - Parameter days: the closed range of days to search.
    /// - Returns: a range of dates in a given closed range of Days.
    func dateRange(in days: ClosedRange<Day>) -> Range<Date> {
        startDate(of: days.lowerBound) ..< startDate(of: days.upperBound.next)
    }
    
    /// Returns a range of dates in a given Month.
    ///
    /// - Parameter month: the month to search.
    /// - Returns: a range of dates in a given Month.
    func dateRange(in month: Month) -> Range<Date> {
        startDate(of: month) ..< startDate(of: month.next)
    }
    
    /// Returns a range of dates in a given range of Months.
    ///
    /// - Parameter months: the range of months to search.
    /// - Returns: a range of dates in a given range of Months.
    func dateRange(in months: Range<Month>) -> Range<Date> {
        startDate(of: months.lowerBound) ..< startDate(of: months.upperBound)
    }
    
    /// Returns a range of dates in a given closed range of Months.
    ///
    /// - Parameter months: the closed range of months to search.
    /// - Returns: a range of dates in a given closed range of Months.
    func dateRange(in months: ClosedRange<Month>) -> Range<Date> {
        startDate(of: months.lowerBound) ..< startDate(of: months.upperBound.next)
    }
    
    /// Returns a range of dates in a given Year.
    ///
    /// - Parameter year: the year to search.
    /// - Returns: a range of dates in a given Year.
    func dateRange(in year: Year) -> Range<Date> {
        startDate(of: year) ..< startDate(of: year.next)
    }
    
    /// Returns a range of dates in a given range of Years.
    ///
    /// - Parameter years: the range of years to search.
    /// - Returns: a range of dates in a given range of Years.
    func dateRange(in years: Range<Year>) -> Range<Date> {
        startDate(of: years.lowerBound) ..< startDate(of: years.upperBound)
    }
    
    /// Returns a range of dates in a given closed range of Years.
    ///
    /// - Parameter years: the closed range of years to search.
    /// - Returns: a range of dates in a given closed range of Years.
    func dateRange(in years: ClosedRange<Year>) -> Range<Date> {
        startDate(of: years.lowerBound) ..< startDate(of: years.upperBound.next)
    }
    
    /// Returns the range of days in a given month as a half-open range.
    ///
    /// The returned range is `[firstDay, dayAfterLastDay)`, which is convenient for iteration and
    /// filtering with `>= start && < end`.
    ///
    /// - Parameter month: the month to search.
    /// - Returns: a half-open range of days in the month.
    func days(asRangeIn month: Month) -> Range<Day> {
        firstDay(of: month) ..< lastDay(of: month).next
    }
    
    /// Returns the range of days in a given month as a closed range.
    ///
    /// The returned range includes both the first and the last day of the month.
    ///
    /// - Parameter month: the month to search.
    /// - Returns: a closed range of days in the month.
    func days(asClosedRangeIn month: Month) -> ClosedRange<Day> {
        firstDay(of: month) ... lastDay(of: month)
    }
    
    /// Returns the range of days in a given year as a half-open range.
    ///
    /// The returned range is `[firstDay, dayAfterLastDay)`, which is convenient for iteration and
    /// filtering with `>= start && < end`.
    ///
    /// - Parameter year: the year to search.
    /// - Returns: a half-open range of days in the year.
    func days(asRangeIn year: Year) -> Range<Day> {
        firstDay(of: year) ..< lastDay(of: year).next
    }
    
    /// Returns the range of days in a given year as a closed range.
    ///
    /// The returned range includes both the first and the last day of the year.
    ///
    /// - Parameter year: the year to search.
    /// - Returns: a closed range of days in the year.
    func days(asClosedRangeIn year: Year) -> ClosedRange<Day> {
        firstDay(of: year) ... lastDay(of: year)
    }
    
    /// Returns the range of months in a given year as a half-open range.
    ///
    /// The returned range is `[firstMonth, monthAfterLastMonth)`, which is convenient for iteration and
    /// filtering with `>= start && < end`.
    ///
    /// - Parameter year: the year to search.
    /// - Returns: a half-open range of months in the year.
    func months(asRangeIn year: Year) -> Range<Month> {
        firstMonth(of: year) ..< lastMonth(of: year).next
    }
    
    /// Returns the range of months in a given year as a closed range.
    ///
    /// The returned range includes both the first and the last month of the year.
    ///
    /// - Parameter year: the year to search.
    /// - Returns: a closed range of months in the year.
    func months(asClosedRangeIn year: Year) -> ClosedRange<Month> {
        firstMonth(of: year) ... lastMonth(of: year)
    }
}
