import Foundation

/// "What's 18 percent of 2450", "10 miles in kilometers": reckoned here, exactly, without AI.
public enum Sums {
    public static func answer(_ said: String) -> String? {
        var text = said.lowercased().replacing("’", with: "'").replacing("what is", with: "what's")
        if let start = text.first(#"^(what's|how much is|how much's|calculate|work out|convert|tell me|and|so|how many)\b[ ,]*"#) {
            let isCount = start.parts[1] == "how many"
            text.removeSubrange(start.range)
            // "How many kilometers is 10 miles" asks it the other way round.
            if isCount, let found = text.first(#"^([a-z ]+?) (?:is|are|in|are in|are there in|do i get for) (?:an? )?(.+)$"#), let to = found.parts[1], let from = found.parts[2] { return convert((from.first(#"^[\d.]"#) == nil ? "1 " : "") + from + " in " + to) }
        }
        text = text.trimmingCharacters(in: CharacterSet(charactersIn: " ?.!"))
        return convert(text) ?? reckon(text)
    }

    // MARK: Units

    private static let units: [(names: [String], unit: Dimension, name: String)] = [
        (["kilometers", "kilometres", "kilometer", "kilometre", "km", "kms"], UnitLength.kilometers, "kilometers"), (["miles", "mile", "mi"], UnitLength.miles, "miles"), (["meters", "metres", "meter", "metre", "m"], UnitLength.meters, "meters"),
        (["centimeters", "centimetres", "centimeter", "centimetre", "cm"], UnitLength.centimeters, "centimeters"), (["inches", "inch"], UnitLength.inches, "inches"), (["feet", "foot", "ft"], UnitLength.feet, "feet"),
        (["kilograms", "kilogram", "kilos", "kilo", "kg", "kgs"], UnitMass.kilograms, "kilograms"), (["grams", "gram", "g"], UnitMass.grams, "grams"), (["pounds", "pound", "lbs", "lb"], UnitMass.pounds, "pounds"), (["ounces", "ounce", "oz"], UnitMass.ounces, "ounces"),
        (["celsius", "degrees celsius", "c"], UnitTemperature.celsius, "degrees Celsius"), (["fahrenheit", "degrees fahrenheit", "f"], UnitTemperature.fahrenheit, "degrees Fahrenheit"),
        (["liters", "litres", "liter", "litre", "l"], UnitVolume.liters, "liters"), (["milliliters", "millilitres", "ml"], UnitVolume.milliliters, "milliliters"), (["cups", "cup"], UnitVolume.cups, "cups"), (["gallons", "gallon"], UnitVolume.gallons, "gallons"),
        (["hours", "hour"], UnitDuration.hours, "hours"), (["minutes", "minute"], UnitDuration.minutes, "minutes"), (["seconds", "second"], UnitDuration.seconds, "seconds"),
    ]

    private static func convert(_ text: String) -> String? {
        guard let found = text.first(#"^([\d.,]+|an?) ([a-z ]+?) (?:in|to|into|as) ([a-z ]+)$"#), let number = found.parts[1].flatMap({ $0.first == "a" ? 1 : Double($0.replacing(",", with: "")) }),
              let from = units.first(where: { $0.names.contains(found.parts[2] ?? "") }), let to = units.first(where: { $0.names.contains(found.parts[3] ?? "") }), from.name != to.name, type(of: from.unit) == type(of: to.unit) else { return nil }
        let result = Measurement(value: number, unit: from.unit).converted(to: to.unit).value
        return "\(said(number)) \(from.name) is \(said(result, places: 2)) \(to.name)"
    }

    // MARK: Numbers

    private static func reckon(_ words: String) -> String? {
        var text = words
        // Only numbers and signs may be left, so no sentence is taken for a sum.
        for (word, sign) in [(#"(\d),(?=\d{2,3}\b)"#, "$1"), (#" ?(?:percent|per cent) of "#, "/100*"), (#"% of "#, "/100*"), (#" ?(?:multiplied by|times|x) ?(?=[\d(])"#, "*"), (#" ?(?:divided by|over) ?"#, "/"), (#" ?plus ?"#, "+"), (#" ?minus ?"#, "-"), (#"×"#, "*"), (#"÷"#, "/")] {
            text = text.replacingOccurrences(of: word, with: sign, options: .regularExpression)
        }
        text = text.replacing(" ", with: "")
        guard text.first(#"^[-(]*\d[\d.()+*/-]*$"#) != nil, text.first(#"\d[+*/-]+\(*\d"#) != nil else { return nil }
        var rest = Substring(text)
        guard let result = sum(&rest), rest.isEmpty, result.isFinite else { return nil }
        return "That's \(said(result, places: 4))"
    }

    private static func sum(_ text: inout Substring) -> Double? {
        guard var left = product(&text) else { return nil }
        while let sign = text.first, sign == "+" || sign == "-" { text.removeFirst(); guard let right = product(&text) else { return nil }; left = sign == "+" ? left + right : left - right }
        return left
    }
    private static func product(_ text: inout Substring) -> Double? {
        guard var left = value(&text) else { return nil }
        while let sign = text.first, sign == "*" || sign == "/" { text.removeFirst(); guard let right = value(&text) else { return nil }; left = sign == "*" ? left * right : left / right }
        return left
    }
    private static func value(_ text: inout Substring) -> Double? {
        if text.first == "-" { text.removeFirst(); return value(&text).map { -$0 } }
        if text.first == "(" { text.removeFirst(); guard let inner = sum(&text), text.first == ")" else { return nil }; text.removeFirst(); return inner }
        let digits = text.prefix { $0.isNumber || $0 == "." }
        text.removeFirst(digits.count)
        return Double(digits)
    }

    static func said(_ number: Double, places: Int = 4) -> String {
        number.formatted(.number.precision(.fractionLength(0...places)).locale(Locale(identifier: "en_IN")))
    }
}
